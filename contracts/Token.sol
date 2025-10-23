pragma solidity 0.7.0;

import "./IERC20.sol";
import "./IMintableToken.sol";
import "./IDividends.sol";
import "./SafeMath.sol";

contract Token is IERC20, IMintableToken, IDividends {
  // ------------------------------------------ //
  // ----- BEGIN: DO NOT EDIT THIS SECTION ---- //
  // ------------------------------------------ //
  using SafeMath for uint256;
  uint256 public totalSupply;
  uint256 public decimals = 18;
  string public name = "Test token";
  string public symbol = "TEST";
  mapping (address => uint256) public balanceOf;
  // ------------------------------------------ //
  // ----- END: DO NOT EDIT THIS SECTION ------ //
  // ------------------------------------------ //

  // ERC-20 allowances: owner => spender => amount
  mapping(address => mapping(address => uint256)) private allowances;

  // Token holders
  address[] private holders;                              // Array of all holders with balance > 0
  mapping(address => uint256) private holderIndex;        // Address => 1-based index in holders array (0 = not in list)

  // Dividends
  mapping(address => uint256) private withdrawableDividends;  // Address => accumulated withdrawable dividends in wei

  // Helper functions for managing holders list

  /**
   * @dev Add an address to the holders list if not already present
   * @param holder Address to add
   */
  function _addHolder(address holder) private {
    if (holderIndex[holder] == 0) {
      holders.push(holder);
      holderIndex[holder] = holders.length;  // 1-based index
    }
  }

  /**
   * @dev Remove an address from the holders list using swap-and-pop
   * @param holder Address to remove
   */
  function _removeHolder(address holder) private {
    uint256 index = holderIndex[holder];
    if (index > 0) {
      uint256 holderArrayIndex = index - 1;  // Convert to 0-based
      uint256 lastIndex = holders.length - 1;

      // If not removing the last element, swap with last
      if (holderArrayIndex != lastIndex) {
        address lastHolder = holders[lastIndex];
        holders[holderArrayIndex] = lastHolder;
        holderIndex[lastHolder] = index;  // Update moved holder's index (1-based)
      }

      holders.pop();
      holderIndex[holder] = 0;  // Mark as not in list
    }
  }

  /**
   * @dev Internal transfer function with holders list management
   * @param from Address to transfer from
   * @param to Address to transfer to
   * @param value Amount to transfer
   */
  function _transfer(address from, address to, uint256 value) private {
    require(balanceOf[from] >= value, "Insufficient balance");

    balanceOf[from] = balanceOf[from].sub(value);
    balanceOf[to] = balanceOf[to].add(value);

    if (balanceOf[from] == 0) {
      _removeHolder(from);
    }
    if (balanceOf[to] > 0) {
      _addHolder(to);
    }
  }

  // IERC20

  function allowance(address owner, address spender) external view override returns (uint256) {
    return allowances[owner][spender];
  }

  function transfer(address to, uint256 value) external override returns (bool) {
    _transfer(msg.sender, to, value);
    return true;
  }

  function approve(address spender, uint256 value) external override returns (bool) {
    allowances[msg.sender][spender] = value;
    return true;
  }

  function transferFrom(address from, address to, uint256 value) external override returns (bool) {
    require(allowances[from][msg.sender] >= value, "Allowance exceeded");
    allowances[from][msg.sender] = allowances[from][msg.sender].sub(value);
    _transfer(from, to, value);
    return true;
  }

  // IMintableToken

  function mint() external payable override {
    require(msg.value > 0, "Must send ETH to mint");

    balanceOf[msg.sender] = balanceOf[msg.sender].add(msg.value);
    totalSupply = totalSupply.add(msg.value);

    if (balanceOf[msg.sender] > 0) {
      _addHolder(msg.sender);
    }
  }

  function burn(address payable dest) external override {
    uint256 amount = balanceOf[msg.sender];
    require(amount > 0, "No tokens to burn");

    balanceOf[msg.sender] = 0;
    totalSupply = totalSupply.sub(amount);
    _removeHolder(msg.sender);

    dest.transfer(amount);
  }

  // IDividends

  function getNumTokenHolders() external view override returns (uint256) {
    return holders.length;
  }

  function getTokenHolder(uint256 index) external view override returns (address) {
    if (index == 0 || index > holders.length) {
      return address(0);
    }
    return holders[index - 1];
  }

  function recordDividend() external payable override {
    require(msg.value > 0, "No ETH sent");

    for (uint256 i = 0; i < holders.length; i++) {
      address holder = holders[i];
      uint256 holderBalance = balanceOf[holder];
      uint256 dividendAmount = msg.value.mul(holderBalance).div(totalSupply);
      withdrawableDividends[holder] = withdrawableDividends[holder].add(dividendAmount);
    }
  }

  function getWithdrawableDividend(address payee) external view override returns (uint256) {
    return withdrawableDividends[payee];
  }

  function withdrawDividend(address payable dest) external override {
    uint256 amount = withdrawableDividends[msg.sender];
    withdrawableDividends[msg.sender] = 0;
    dest.transfer(amount);
  }
}