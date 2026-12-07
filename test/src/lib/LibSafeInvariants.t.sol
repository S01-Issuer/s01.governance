// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {Test} from "forge-std-1.17.0/src/Test.sol";
import {Safe} from "safe-global-safe-smart-account-1.4.1-3/contracts/Safe.sol";
import {LibRainDeploy, SupportedNetwork} from "rain-deploy-0.1.50/src/lib/LibRainDeploy.sol";
import {LibSafe} from "rain-deploy-0.1.50/src/lib/LibSafe.sol";
import {LibSafeInvariants, UnsupportedChainForGovernanceSafe} from "../../../src/lib/LibSafeInvariants.sol";
import {LibSafeInvariantsHarness} from "./LibSafeInvariantsHarness.sol";

/// @title LibSafeInvariantsTest
/// @notice The S01 governance Safe's pins and policy assertion, against Safes
/// built in the local EVM.
contract LibSafeInvariantsTest is Test {
    function chainIds() internal pure returns (uint256[] memory) {
        uint256[] memory ids = new uint256[](6);
        ids[0] = LibSafeInvariants.BASE_CHAIN_ID;
        ids[1] = LibSafeInvariants.ETHEREUM_CHAIN_ID;
        ids[2] = LibSafeInvariants.HYPEREVM_CHAIN_ID;
        ids[3] = LibSafeInvariants.ROBINHOOD_CHAIN_ID;
        ids[4] = LibSafeInvariants.BSC_CHAIN_ID;
        ids[5] = LibSafeInvariants.ZEROG_CHAIN_ID;
        return ids;
    }

    /// @notice A v1.4.1 proxy at the chain's pin over the chain's singleton,
    /// set up with `owners` at the pinned threshold.
    function buildSafe(uint256 chainId, address[] memory owners) internal returns (Safe) {
        // Ethereum's `setupToL2` keeps the L1 singleton; every other chain switches to L2.
        (address singleton, bytes memory singletonCode) = chainId == LibSafeInvariants.ETHEREUM_CHAIN_ID
            ? (LibSafe.SAFE_V1_4_1_L1_SINGLETON, LibSafe.SAFE_V1_4_1_L1_SINGLETON_RUNTIME_CODE)
            : (LibSafe.SAFE_V1_4_1_L2_SINGLETON, LibSafe.SAFE_V1_4_1_L2_SINGLETON_RUNTIME_CODE);
        vm.etch(singleton, singletonCode);
        vm.etch(
            LibSafe.SAFE_V1_4_1_COMPATIBILITY_FALLBACK_HANDLER,
            LibSafe.SAFE_V1_4_1_COMPATIBILITY_FALLBACK_HANDLER_RUNTIME_CODE
        );

        Safe chainSafe = Safe(payable(LibSafeInvariants.safeForChainId(chainId)));
        vm.etch(address(chainSafe), LibSafe.SAFE_V1_4_1_PROXY_RUNTIME_CODE);
        vm.store(address(chainSafe), bytes32(0), bytes32(uint256(uint160(singleton))));
        chainSafe.setup(
            owners,
            LibSafeInvariants.GOVERNANCE_SAFE_THRESHOLD,
            address(0),
            "",
            LibSafe.SAFE_V1_4_1_COMPATIBILITY_FALLBACK_HANDLER,
            address(0),
            0,
            payable(address(0))
        );
        return chainSafe;
    }

    /// @notice Every factory-derived pin equals the derivation from the pinned
    /// initializer, and Base's does not.
    function testGovernanceSafePinsMatchDerivation() external pure {
        address derived = LibSafeInvariants.expectedGovernanceSafeAddress();
        assertEq(LibSafeInvariants.safeForChainId(LibSafeInvariants.ETHEREUM_CHAIN_ID), derived, "ethereum");
        assertEq(LibSafeInvariants.safeForChainId(LibSafeInvariants.HYPEREVM_CHAIN_ID), derived, "hyperevm");
        assertEq(LibSafeInvariants.safeForChainId(LibSafeInvariants.ROBINHOOD_CHAIN_ID), derived, "robinhood");
        assertEq(LibSafeInvariants.safeForChainId(LibSafeInvariants.BSC_CHAIN_ID), derived, "bsc");
        assertEq(LibSafeInvariants.safeForChainId(LibSafeInvariants.ZEROG_CHAIN_ID), derived, "zerog");
        assertNotEq(LibSafeInvariants.safeForChainId(LibSafeInvariants.BASE_CHAIN_ID), derived, "base");
    }

    function testSafeForChainIdResolvesBaseAndEthereumPins() external pure {
        assertEq(
            LibSafeInvariants.safeForChainId(LibSafeInvariants.BASE_CHAIN_ID),
            LibSafeInvariants.GOVERNANCE_SAFE_BASE,
            "base"
        );
        assertEq(
            LibSafeInvariants.safeForChainId(LibSafeInvariants.ETHEREUM_CHAIN_ID),
            LibSafeInvariants.GOVERNANCE_SAFE_ETHEREUM,
            "ethereum"
        );
    }

    /// @notice An unpinned chain reverts with its chain id rather than
    /// resolving another chain's Safe.
    function testSafeForChainIdRevertsOnUnpinnedChain(uint256 chainId) external {
        uint256[] memory ids = chainIds();
        for (uint256 i = 0; i < ids.length; i++) {
            vm.assume(chainId != ids[i]);
        }
        LibSafeInvariantsHarness harness = new LibSafeInvariantsHarness();
        vm.expectRevert(abi.encodeWithSelector(UnsupportedChainForGovernanceSafe.selector, chainId));
        harness.callSafeForChainId(chainId);
    }

    /// @notice Every chain's Safe built at its pin in the policy passes the
    /// policy assertion.
    function testGovernanceSafePolicyHoldsOnEveryChain() external {
        uint256[] memory ids = chainIds();
        for (uint256 i = 0; i < ids.length; i++) {
            uint256 snapshot = vm.snapshotState();
            Safe safe = buildSafe(ids[i], LibSafeInvariants.expectedOwners());
            LibSafeInvariants.assertGovernanceSafePolicy(safe);
            vm.revertToState(snapshot);
        }
    }

    /// @notice The owner check is a set check: a Safe listing the owners in
    /// creation order still passes.
    function testGovernanceSafePolicyAcceptsCreationOwnerOrder() external {
        uint256[] memory ids = chainIds();
        for (uint256 i = 0; i < ids.length; i++) {
            uint256 snapshot = vm.snapshotState();
            Safe safe = buildSafe(ids[i], LibSafeInvariants.governanceSafeCreationOwners());
            assertNotEq(safe.getOwners()[0], LibSafeInvariants.expectedOwners()[0], "owner order differs");
            LibSafeInvariants.assertGovernanceSafePolicy(safe);
            vm.revertToState(snapshot);
        }
    }

    /// @notice On every chain the active-chain entry point asserts that
    /// chain's Safe and returns its pin.
    function testActiveChainGovernanceSafeReturnsTheChainPin() external {
        uint256[] memory ids = chainIds();
        for (uint256 i = 0; i < ids.length; i++) {
            uint256 snapshot = vm.snapshotState();
            vm.chainId(ids[i]);
            buildSafe(ids[i], LibSafeInvariants.expectedOwners());
            assertEq(
                LibSafeInvariants.assertActiveChainGovernanceSafe(block.chainid),
                LibSafeInvariants.safeForChainId(ids[i])
            );
            vm.revertToState(snapshot);
        }
    }

    /// @notice The 0G chain id is the one the `rain-deploy` catalogue gives
    /// the `zerog` network.
    function testZerogChainIdIsTheCatalogueChainId() external pure {
        string[] memory names = new string[](1);
        names[0] = LibRainDeploy.ZEROG;
        SupportedNetwork[] memory configs = LibRainDeploy.declaredNetworkConfigs(names);
        assertEq(configs[0].chainId, LibSafeInvariants.ZEROG_CHAIN_ID);
    }
}
