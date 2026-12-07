// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity ^0.8.25;

import {Safe} from "safe-global-safe-smart-account-1.4.1-3/contracts/Safe.sol";
import {LibSafe} from "rain-deploy-0.1.51/src/lib/LibSafe.sol";
import {LibRainDeploy, SupportedNetwork} from "rain-deploy-0.1.51/src/lib/LibRainDeploy.sol";

error UnsupportedChainForGovernanceSafe(uint256 chainId);

library LibSafeInvariants {
    /// Base's Safe was not created from the shared initializer, so its address differs.
    address internal constant GOVERNANCE_SAFE_BASE = 0xe70d821f3462a074e63b42d0AaC6523faAe1d611;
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

    /// Part of the address; the policy threshold was set afterwards by the owners.
    uint256 internal constant GOVERNANCE_SAFE_CREATION_THRESHOLD = 1;
    uint256 internal constant GOVERNANCE_SAFE_CREATION_SALT_NONCE = 0;
    /// Inert at `payment = 0` but part of the address.
    address internal constant SAFE_PAYMENT_RECEIVER = 0x5afe7A11E7000000000000000000000000000000;

    /// Order is part of the address.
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

    /// Ethereum creation tx 0x8825d68e…da39.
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

    function governanceSafePins() internal pure returns (string[] memory, address[] memory) {
        string[] memory networks = new string[](6);
        address[] memory safes = new address[](6);
        networks[0] = LibRainDeploy.BASE;
        safes[0] = GOVERNANCE_SAFE_BASE;
        networks[1] = LibRainDeploy.ETHEREUM;
        safes[1] = GOVERNANCE_SAFE_ETHEREUM;
        networks[2] = LibRainDeploy.HYPEREVM;
        safes[2] = GOVERNANCE_SAFE_HYPEREVM;
        networks[3] = LibRainDeploy.ROBINHOOD;
        safes[3] = GOVERNANCE_SAFE_ROBINHOOD;
        networks[4] = LibRainDeploy.BSC;
        safes[4] = GOVERNANCE_SAFE_BSC;
        networks[5] = LibRainDeploy.ZEROG;
        safes[5] = GOVERNANCE_SAFE_ZEROG;
        return (networks, safes);
    }

    function safeForChainId(uint256 chainId) internal pure returns (address) {
        (string[] memory networks, address[] memory safes) = governanceSafePins();
        SupportedNetwork[] memory configs = LibRainDeploy.declaredNetworkConfigs(networks);
        for (uint256 i = 0; i < configs.length; i++) {
            if (configs[i].chainId == chainId) {
                return safes[i];
            }
        }
        revert UnsupportedChainForGovernanceSafe(chainId);
    }

    /// Owners are a set: `getOwners()` order depends on the order owners were added per chain.
    function assertGovernanceSafePolicy(Safe safe) internal view {
        LibSafe.assertLockedDown(safe);
        LibSafe.assertOwnersAsSet(safe, expectedOwners());
        LibSafe.assertThreshold(safe, GOVERNANCE_SAFE_THRESHOLD);
    }

    function assertActiveChainGovernanceSafe(uint256 chainId) internal view returns (address) {
        address safe = safeForChainId(chainId);
        assertGovernanceSafePolicy(Safe(payable(safe)));
        return safe;
    }
}
