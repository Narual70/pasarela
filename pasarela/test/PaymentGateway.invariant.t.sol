// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {PaymentGateway, IReceiptNFT} from "../src/PaymentGateway.sol";
import {PagoToken} from "../src/PagoToken.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";
import {GatewayHandler} from "./handlers/GatewayHandler.sol";

contract PaymentGatewayInvariantTest is Test {
    PagoToken internal token;
    PaymentReceipt internal nft;
    PaymentGateway internal gw;
    GatewayHandler internal handler;

    address internal owner = makeAddr("owner");
    uint16 internal constant INITIAL_FEE_BPS = 250;
    string internal constant INITIAL_RECEIPT_URI = "ipfs://bafybeigdyrzt5sfp7udm7hu76uh7y26nf3efuylqabf3oclgtqy55fbzdi";

    function setUp() public {
        vm.startPrank(owner);
        token = new PagoToken(owner);
        nft = new PaymentReceipt(owner, INITIAL_RECEIPT_URI);
        gw = new PaymentGateway(
            IERC20(address(token)),
            IReceiptNFT(address(nft)),
            owner,
            INITIAL_FEE_BPS
        );
        nft.setMinter(address(gw));
        vm.stopPrank();

        handler = new GatewayHandler(token, gw, owner);
        targetContract(address(handler));
    }

    function invariant_balanceMatchesAccounting() public view {
        assertEq(
            token.balanceOf(address(gw)),
            handler.totalPaid() - handler.totalWithdrawn()
        );
    }

    function invariant_solvent() public view {
        uint256 totalPending;
        uint256 len = handler.merchantsLength();
        for (uint256 i = 0; i < len; i++) {
            totalPending += gw.pending(handler.merchants(i));
        }

        uint256 obligations = gw.accruedFees() + totalPending;
        assertLe(obligations, token.balanceOf(address(gw)));
    }
}