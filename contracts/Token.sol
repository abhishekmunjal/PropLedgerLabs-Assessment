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


  // ERC20 events (must be declared since they're not in IERC20)
  event Transfer(address indexed from, address indexed to, uint256 value);
  event Approval(address indexed owner, address indexed spender, uint256 value);

  // Custom variables for token functionality
  mapping (address => mapping (address => uint256)) private _allowances;
  
  // Variables for holder tracking
  address[] private _holders;
  mapping (address => bool) private _isHolder;
  mapping (address => uint256) private _holderIndex;
  
  // Variables for dividend tracking
  mapping (address => uint256) private _dividendBalance;
  uint256 private _totalDividends;
  mapping (address => uint256) private _lastDividendIndex;

  // IERC20

  function allowance(address owner, address spender) external view override returns (uint256) {
    return _allowances[owner][spender];
  }

  function transfer(address to, uint256 value) external override returns (bool) {
    require(to != address(0), "Transfer to zero address");
    require(value <= balanceOf[msg.sender], "Insufficient balance");
    
    _transfer(msg.sender, to, value);
    return true;
  }

  function approve(address spender, uint256 value) external override returns (bool) {
    require(spender != address(0), "Approve to zero address");
    
    _allowances[msg.sender][spender] = value;
    emit Approval(msg.sender, spender, value);
    return true;
  }

  function transferFrom(address from, address to, uint256 value) external override returns (bool) {
    require(from != address(0), "Transfer from zero address");
    require(to != address(0), "Transfer to zero address");
    require(value <= balanceOf[from], "Insufficient balance");
    require(value <= _allowances[from][msg.sender], "Insufficient allowance");
    
    _allowances[from][msg.sender] = _allowances[from][msg.sender].sub(value);
    _transfer(from, to, value);
    return true;
  }

  // IMintableToken

  function mint() external payable override {
    require(msg.value > 0, "Must send ETH to mint tokens");
    
    _mint(msg.sender, msg.value);
  }

  function burn(address payable dest) external override {
    uint256 amount = balanceOf[msg.sender];
    require(amount > 0, "No tokens to burn");
    
    _burn(msg.sender, amount);
    
    // Transfer ETH to destination
    dest.transfer(amount);
  }

  // IDividends

  function getNumTokenHolders() external view override returns (uint256) {
    return _holders.length;
  }

  function getTokenHolder(uint256 index) external view override returns (address) {
    require(index > 0 && index <= _holders.length, "Invalid index");
    return _holders[index - 1];
  }

  function recordDividend() external payable override {
    require(msg.value > 0, "Must send ETH for dividends");
    require(_holders.length > 0, "No token holders");
    
    _totalDividends = _totalDividends.add(msg.value);
    
    // Record dividend for all current holders
    for (uint256 i = 0; i < _holders.length; i++) {
      address holder = _holders[i];
      uint256 holderBalance = balanceOf[holder];
      if (holderBalance > 0) {
        uint256 dividendAmount = msg.value.mul(holderBalance).div(totalSupply);
        _dividendBalance[holder] = _dividendBalance[holder].add(dividendAmount);
      }
    }
  }

  function getWithdrawableDividend(address payee) external view override returns (uint256) {
    return _dividendBalance[payee];
  }

  function withdrawDividend(address payable dest) external override {
    uint256 amount = _dividendBalance[msg.sender];
    require(amount > 0, "No dividends to withdraw");
    
    _dividendBalance[msg.sender] = 0;
    dest.transfer(amount);
  }

  // Internal functions

  function _transfer(address from, address to, uint256 value) internal {
    balanceOf[from] = balanceOf[from].sub(value);
    
    // Handle the case where to is a new holder or zero address
    if (to != address(0) && value > 0) {
      if (balanceOf[to] == 0 && !_isHolder[to]) {
        _addHolder(to);
      }
      balanceOf[to] = balanceOf[to].add(value);
    }
    
    // Remove from if balance becomes zero
    if (balanceOf[from] == 0 && _isHolder[from]) {
      _removeHolder(from);
    }
    
    emit Transfer(from, to, value);
  }

  function _mint(address account, uint256 amount) internal {
    require(account != address(0), "Mint to zero address");
    
    if (balanceOf[account] == 0 && !_isHolder[account]) {
      _addHolder(account);
    }
    
    balanceOf[account] = balanceOf[account].add(amount);
    totalSupply = totalSupply.add(amount);
    
    emit Transfer(address(0), account, amount);
  }

  function _burn(address account, uint256 amount) internal {
    require(account != address(0), "Burn from zero address");
    require(amount <= balanceOf[account], "Insufficient balance");
    
    balanceOf[account] = balanceOf[account].sub(amount);
    totalSupply = totalSupply.sub(amount);
    
    if (balanceOf[account] == 0 && _isHolder[account]) {
      _removeHolder(account);
    }
    
    emit Transfer(account, address(0), amount);
  }

  function _addHolder(address account) internal {
    _isHolder[account] = true;
    _holderIndex[account] = _holders.length;
    _holders.push(account);
  }

  function _removeHolder(address account) internal {
    require(_isHolder[account], "Not a holder");
    
    uint256 index = _holderIndex[account];
    uint256 lastIndex = _holders.length - 1;
    
    if (index != lastIndex) {
      address lastHolder = _holders[lastIndex];
      _holders[index] = lastHolder;
      _holderIndex[lastHolder] = index;
    }
    
    _holders.pop();
    delete _isHolder[account];
    delete _holderIndex[account];
  }
}