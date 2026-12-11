// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Permit} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Permit.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

interface IReceiptNFT {
    function mintReceipt(address to) external returns (uint256 tokenId);
}

contract PaymentGateway is Ownable, Pausable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint16 public constant MAX_FEE_BPS = 1_000;
    uint256 public constant BPS_DENOMINATOR = 10_000;

    error ZeroAddress();
    error ZeroAmount();
    error FeeTooHigh(uint16 requested, uint16 max);
    error OrderAlreadyPaid(bytes32 orderRef);
    error NothingToWithdraw();

    event PaymentReceived(
        bytes32 indexed orderRef,
        address indexed payer,
        address indexed merchant,
        uint256 amount,
        uint256 fee,
        uint256 receiptId
    );
    event Withdrawn(address indexed merchant, uint256 amount);
    event FeesWithdrawn(address indexed to, uint256 amount);
    event FeeUpdated(uint16 oldFeeBps, uint16 newFeeBps);

    IERC20 public immutable token;
    IReceiptNFT public immutable receipt;

    uint16 public feeBps;
    uint256 public accruedFees;

    mapping(address => uint256) public pending;
    mapping(bytes32 => bool) public paid;

    constructor(
        IERC20 _token,
        IReceiptNFT _receipt,
        address initialOwner,
        uint16 _feeBps
    ) Ownable(initialOwner) {
        if (
            address(_token) == address(0) ||
            address(_receipt) == address(0) ||
            initialOwner == address(0)
        ) {
            revert ZeroAddress();
        }
        if (_feeBps > MAX_FEE_BPS) {
            revert FeeTooHigh(_feeBps, MAX_FEE_BPS);
        }

        token = _token;
        receipt = _receipt;
        feeBps = _feeBps;
    }

    function pay(address merchant, uint256 amount, bytes32 orderRef)
        public
        nonReentrant
        whenNotPaused
        returns (uint256 receiptId)
    {
        if (merchant == address(0)) revert ZeroAddress();
        if (amount == 0) revert ZeroAmount();
        if (paid[orderRef]) revert OrderAlreadyPaid(orderRef);

        uint256 fee = (amount * feeBps) / BPS_DENOMINATOR;
        uint256 merchantAmount = amount - fee;

        // Effects
        paid[orderRef] = true;
        pending[merchant] += merchantAmount;
        accruedFees += fee;

        // Interactions
        token.safeTransferFrom(msg.sender, address(this), amount);
        receiptId = receipt.mintReceipt(msg.sender);
        emit PaymentReceived(
            orderRef,
            msg.sender,
            merchant,
            amount,
            fee,
            receiptId
        );
    }

    function payWithPermit(
        address merchant,
        uint256 amount,
        bytes32 orderRef,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external returns (uint256 receiptId) {
        try IERC20Permit(address(token)).permit(
            msg.sender,
            address(this),
            amount,
            deadline,
            v,
            r,
            s
        ) {} catch {}

        return pay(merchant, amount, orderRef);
    }

    function withdraw() external nonReentrant {
        uint256 amount = pending[msg.sender];
        if (amount == 0) revert NothingToWithdraw();

        // Effects before interaction
        pending[msg.sender] = 0;

        token.safeTransfer(msg.sender, amount);
        emit Withdrawn(msg.sender, amount);
    }

    function withdrawFees(address to) external nonReentrant onlyOwner{
        if (to == address(0)) revert ZeroAddress();

        uint256 amount = accruedFees;
        if (amount == 0) revert NothingToWithdraw();

        accruedFees = 0;

        token.safeTransfer(to, amount);
        emit FeesWithdrawn(to, amount);
    }

    function setFeeBps(uint16 newFeeBps) external onlyOwner {
        if (newFeeBps > MAX_FEE_BPS) {
            revert FeeTooHigh(newFeeBps, MAX_FEE_BPS);
        }

        uint16 oldFeeBps = feeBps;
        feeBps = newFeeBps;
        emit FeeUpdated(oldFeeBps, newFeeBps);
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }
}