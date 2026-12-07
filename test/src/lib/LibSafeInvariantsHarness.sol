// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {LibSafeInvariants} from "../../../src/lib/LibSafeInvariants.sol";

/// @title LibSafeInvariantsHarness
/// @notice External calls into the library so `vm.expectRevert` can catch its
/// reverts.
contract LibSafeInvariantsHarness {
    function callSafeForChainId(uint256 chainId) external pure returns (address) {
        return LibSafeInvariants.safeForChainId(chainId);
    }
}
