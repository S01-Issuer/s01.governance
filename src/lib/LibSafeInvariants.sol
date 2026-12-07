// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity ^0.8.25;

import {Safe} from "safe-global-safe-smart-account-1.4.1-3/contracts/Safe.sol";
import {LibSafe} from "rain-deploy-0.1.50/src/lib/LibSafe.sol";

/// @notice No S01 governance Safe is pinned for the chain. A typed revert, never
/// a fallback to another chain's Safe.
/// @param chainId The chain id with no pinned governance Safe.
error UnsupportedChainForGovernanceSafe(uint256 chainId);

/// @title LibSafeInvariants
/// @notice The S01 governance Safe's pins (address per chain, owners,
/// threshold, the initializer every factory-derived chain's Safe was created
/// from) and the policy assertion over them. Everything generic to a Safe
/// v1.4.1 is `rain-deploy`'s `LibSafe`.
library LibSafeInvariants {
    uint256 internal constant BASE_CHAIN_ID = 8453;
    uint256 internal constant ETHEREUM_CHAIN_ID = 1;
    uint256 internal constant HYPEREVM_CHAIN_ID = 999;
    uint256 internal constant ROBINHOOD_CHAIN_ID = 4663;
    uint256 internal constant BSC_CHAIN_ID = 56;
    uint256 internal constant ZEROG_CHAIN_ID = 16661;

    /// @notice Base's Safe was not created from the shared initializer, so its
    /// address differs from every other chain's.
    address internal constant GOVERNANCE_SAFE_BASE = 0xe70d821f3462a074e63b42d0AaC6523faAe1d611;
    /// @notice Created from `governanceSafeInitializer()` through the canonical
    /// proxy factory; every chain below shares this CREATE2 address.
    address internal constant GOVERNANCE_SAFE_ETHEREUM = 0x3840aeDaEc8e82f79d8F6a8F6ADCa271E13E0329;
    address internal constant GOVERNANCE_SAFE_HYPEREVM = 0x3840aeDaEc8e82f79d8F6a8F6ADCa271E13E0329;
    address internal constant GOVERNANCE_SAFE_ROBINHOOD = 0x3840aeDaEc8e82f79d8F6a8F6ADCa271E13E0329;
    address internal constant GOVERNANCE_SAFE_BSC = 0x3840aeDaEc8e82f79d8F6a8F6ADCa271E13E0329;
    address internal constant GOVERNANCE_SAFE_ZEROG = 0x3840aeDaEc8e82f79d8F6a8F6ADCa271E13E0329;

    uint256 internal constant GOVERNANCE_SAFE_THRESHOLD = 3;

    address internal constant GOVERNANCE_SAFE_OWNER_1 = 0x4746095B1Ea1A84446d34448f44e74D3d51f92F2;
    address internal constant GOVERNANCE_SAFE_OWNER_2 = 0xceC2cb8B8EE4000FFA3F8a7f8E0Fa0A3E3DAb72d;
    address internal constant GOVERNANCE_SAFE_OWNER_3 = 0x8D5901d8aE48101B59400235ad8614A2e0510466;
    address internal constant GOVERNANCE_SAFE_OWNER_4 = 0xC1C89b7f5448F447d59f920456A9610f6b2544bC;
    address internal constant GOVERNANCE_SAFE_OWNER_5 = 0xAB92b327c97A6E7461cBd76E2a789E5e106FF87e;
    address internal constant GOVERNANCE_SAFE_OWNER_TDM = 0x5CCd3cE683b66ff271DDB8915fF528b8fcFa23c2;

    /// @notice The pinned owner set, in Base's `getOwners()` order.
    function expectedOwners() internal pure returns (address[] memory) {
        address[] memory owners = new address[](6);
        owners[0] = GOVERNANCE_SAFE_OWNER_1;
        owners[1] = GOVERNANCE_SAFE_OWNER_2;
        owners[2] = GOVERNANCE_SAFE_OWNER_3;
        owners[3] = GOVERNANCE_SAFE_OWNER_4;
        owners[4] = GOVERNANCE_SAFE_OWNER_5;
        owners[5] = GOVERNANCE_SAFE_OWNER_TDM;
        return owners;
    }

    /// @notice Part of the initializer and therefore of the address; the
    /// policy threshold is applied afterwards by the owners.
    uint256 internal constant GOVERNANCE_SAFE_CREATION_THRESHOLD = 1;
    uint256 internal constant GOVERNANCE_SAFE_CREATION_SALT_NONCE = 0;
    /// @notice The `paymentReceiver` the Safe UI wrote into the creation. Inert
    /// at `payment = 0`, but part of the initializer and therefore of the address.
    address internal constant SAFE_PAYMENT_RECEIVER = 0x5afe7A11E7000000000000000000000000000000;

    /// @notice The owners in the order the Ethereum creation listed them; the
    /// order is part of the initializer bytes.
    function governanceSafeCreationOwners() internal pure returns (address[] memory) {
        address[] memory owners = new address[](6);
        owners[0] = GOVERNANCE_SAFE_OWNER_5;
        owners[1] = GOVERNANCE_SAFE_OWNER_1;
        owners[2] = GOVERNANCE_SAFE_OWNER_2;
        owners[3] = GOVERNANCE_SAFE_OWNER_3;
        owners[4] = GOVERNANCE_SAFE_OWNER_4;
        owners[5] = GOVERNANCE_SAFE_OWNER_TDM;
        return owners;
    }

    /// @notice The exact `Safe.setup` calldata of the Ethereum creation
    /// (tx 0x8825d68e…da39), which every factory-derived pin replays.
    function governanceSafeInitializer() internal pure returns (bytes memory) {
        return abi.encodeWithSignature(
            "setup(address[],uint256,address,bytes,address,address,uint256,address)",
            governanceSafeCreationOwners(),
            GOVERNANCE_SAFE_CREATION_THRESHOLD,
            LibSafe.SAFE_V1_4_1_TO_L2_SETUP,
            abi.encodeWithSignature("setupToL2(address)", LibSafe.SAFE_V1_4_1_L2_SINGLETON),
            LibSafe.SAFE_V1_4_1_COMPATIBILITY_FALLBACK_HANDLER,
            address(0),
            uint256(0),
            SAFE_PAYMENT_RECEIVER
        );
    }

    /// @notice The address `createProxyWithNonce` derives for the initializer
    /// on any chain, independent of the sender.
    function expectedGovernanceSafeAddress() internal pure returns (address) {
        bytes32 salt = keccak256(
            abi.encodePacked(keccak256(governanceSafeInitializer()), GOVERNANCE_SAFE_CREATION_SALT_NONCE)
        );
        // forge-lint: disable-next-line(unsafe-typecast)
        return address(
            uint160(
                uint256(
                    keccak256(
                        abi.encodePacked(
                            hex"ff", LibSafe.SAFE_V1_4_1_PROXY_FACTORY, salt, LibSafe.SAFE_V1_4_1_L1_PROXY_INITCODE_HASH
                        )
                    )
                )
            )
        );
    }

    /// @notice The governance Safe pinned for `chainId`. Reverts
    /// `UnsupportedChainForGovernanceSafe` for an unpinned chain.
    function safeForChainId(uint256 chainId) internal pure returns (address) {
        if (chainId == BASE_CHAIN_ID) {
            return GOVERNANCE_SAFE_BASE;
        }
        if (chainId == ETHEREUM_CHAIN_ID) {
            return GOVERNANCE_SAFE_ETHEREUM;
        }
        if (chainId == HYPEREVM_CHAIN_ID) {
            return GOVERNANCE_SAFE_HYPEREVM;
        }
        if (chainId == ROBINHOOD_CHAIN_ID) {
            return GOVERNANCE_SAFE_ROBINHOOD;
        }
        if (chainId == BSC_CHAIN_ID) {
            return GOVERNANCE_SAFE_BSC;
        }
        if (chainId == ZEROG_CHAIN_ID) {
            return GOVERNANCE_SAFE_ZEROG;
        }
        revert UnsupportedChainForGovernanceSafe(chainId);
    }

    /// @notice Assert `safe` carries the governance policy: locked down, the
    /// pinned owner set and the pinned threshold. Same policy on every chain.
    /// @dev Owners are checked as a set: `getOwners()` order is an artifact of
    /// the order owners were added on that chain. Singleton L1/L2 tolerance is
    /// `LibSafe.assertLockedDown`'s.
    function assertGovernanceSafePolicy(Safe safe) internal view {
        LibSafe.assertLockedDown(safe);
        LibSafe.assertOwnersAsSet(safe, expectedOwners());
        LibSafe.assertThreshold(safe, GOVERNANCE_SAFE_THRESHOLD);
    }

    /// @notice Resolve `chainId`'s governance Safe and assert its policy.
    /// @return The chain's governance Safe, proven in-policy.
    function assertActiveChainGovernanceSafe(uint256 chainId) internal view returns (address) {
        address safe = safeForChainId(chainId);
        assertGovernanceSafePolicy(Safe(payable(safe)));
        return safe;
    }
}
