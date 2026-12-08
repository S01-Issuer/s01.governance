// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {Test} from "forge-std-1.17.0/src/Test.sol";
import {Safe} from "safe-global-safe-smart-account-1.4.1-3/contracts/Safe.sol";
import {LibRainDeploy, SupportedNetwork} from "rain-deploy-0.1.53/src/lib/LibRainDeploy.sol";
import {LibSafe} from "rain-deploy-0.1.53/src/lib/LibSafe.sol";
import {LibSafeInvariants, UnsupportedChainForGovernanceSafe} from "../../../src/lib/LibSafeInvariants.sol";
import {LibSafeInvariantsHarness} from "./LibSafeInvariantsHarness.sol";

contract LibSafeInvariantsTest is Test {
    function chainIdOf(string memory network) internal pure returns (uint256) {
        string[] memory names = new string[](1);
        names[0] = network;
        return LibRainDeploy.declaredNetworkConfigs(names)[0].chainId;
    }

    function chainIds() internal pure returns (uint256[] memory) {
        (string[] memory networks,) = LibSafeInvariants.governanceSafePins();
        SupportedNetwork[] memory configs = LibRainDeploy.declaredNetworkConfigs(networks);
        uint256[] memory ids = new uint256[](configs.length);
        for (uint256 i = 0; i < configs.length; i++) {
            ids[i] = configs[i].chainId;
        }
        return ids;
    }

    function buildSafe(uint256 chainId, address[] memory owners) internal returns (Safe) {
        // Ethereum's `setupToL2` keeps the L1 singleton; every other chain switches to L2.
        (address singleton, bytes memory singletonCode) = chainId == chainIdOf(LibRainDeploy.ETHEREUM)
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

    function testGovernanceSafePinsMatchDerivation() external pure {
        address derived = LibSafeInvariants.expectedGovernanceSafeAddress();
        assertEq(LibSafeInvariants.safeForChainId(chainIdOf(LibRainDeploy.ETHEREUM)), derived, "ethereum");
        assertEq(LibSafeInvariants.safeForChainId(chainIdOf(LibRainDeploy.HYPEREVM)), derived, "hyperevm");
        assertEq(LibSafeInvariants.safeForChainId(chainIdOf(LibRainDeploy.ROBINHOOD)), derived, "robinhood");
        assertEq(LibSafeInvariants.safeForChainId(chainIdOf(LibRainDeploy.BSC)), derived, "bsc");
        assertEq(LibSafeInvariants.safeForChainId(chainIdOf(LibRainDeploy.ZEROG)), derived, "zerog");
        assertNotEq(LibSafeInvariants.safeForChainId(chainIdOf(LibRainDeploy.BASE)), derived, "base");
    }

    function testSafeForChainIdResolvesBaseAndEthereumPins() external pure {
        assertEq(
            LibSafeInvariants.safeForChainId(chainIdOf(LibRainDeploy.BASE)),
            LibSafeInvariants.GOVERNANCE_SAFE_BASE,
            "base"
        );
        assertEq(
            LibSafeInvariants.safeForChainId(chainIdOf(LibRainDeploy.ETHEREUM)),
            LibSafeInvariants.GOVERNANCE_SAFE_ETHEREUM,
            "ethereum"
        );
    }

    function testSafeForChainIdRevertsOnUnpinnedChain(uint256 chainId) external {
        uint256[] memory ids = chainIds();
        for (uint256 i = 0; i < ids.length; i++) {
            vm.assume(chainId != ids[i]);
        }
        LibSafeInvariantsHarness harness = new LibSafeInvariantsHarness();
        vm.expectRevert(abi.encodeWithSelector(UnsupportedChainForGovernanceSafe.selector, chainId));
        harness.callSafeForChainId(chainId);
    }

    function testGovernanceSafePolicyHoldsOnEveryChain() external {
        uint256[] memory ids = chainIds();
        for (uint256 i = 0; i < ids.length; i++) {
            uint256 snapshot = vm.snapshotState();
            Safe safe = buildSafe(ids[i], LibSafeInvariants.expectedOwners());
            LibSafeInvariants.assertGovernanceSafePolicy(safe);
            vm.revertToState(snapshot);
        }
    }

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
}
