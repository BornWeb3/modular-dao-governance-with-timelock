// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

// Контракт таймлока — откладывает выполнение действий governance
contract Timelock {

    // Структура одной транзакции (операции)
    struct Transaction {
        address target;      // адрес контракта, который будем вызывать
        bytes callData;      // данные для вызова функции (encoded)
        uint256 executeTime; // время, когда можно выполнить
        bool queued;         // добавлена ли в очередь
        bool executed;       // выполнена ли
    }

    address public governance; // адрес governance (кто управляет)
    address private immutable _initialGovernance; // изначальный governance (для безопасности)
    uint256 public immutable delay; // задержка перед выполнением (в секундах)

    uint256 public transactionCount; // счетчик всех транзакций

    // хранилище транзакций по ID
    mapping(uint256 => Transaction) public transactions;

    // событие — транзакция поставлена в очередь
    event TransactionQueued(
        uint256 indexed txId,
        address indexed target,
        bytes callData,
        uint256 executeTime
    );

    // событие — транзакция выполнена
    event TransactionExecuted(
        uint256 indexed txId,
        address indexed target,
        bytes callData,
        bool success
    );

    // модификатор — только governance может вызывать
    modifier onlyGovernance() {
        require(msg.sender == governance, "ONLY_GOVERNANCE");
        _;
    }

    // конструктор — задаем governance и задержку
    constructor(address governanceAddress, uint256 delaySeconds) {
        require(governanceAddress != address(0), "ZERO_GOVERNANCE"); // проверка адреса
        require(delaySeconds > 0, "ZERO_DELAY"); // задержка не может быть 0

        governance = governanceAddress;
        _initialGovernance = governanceAddress;
        delay = delaySeconds;
    }

    // добавить транзакцию в очередь
    function queueTransaction(
        address target,
        bytes calldata callData
    ) external onlyGovernance returns (uint256 txId) {

        require(target != address(0), "ZERO_TARGET"); // проверка адреса

        txId = transactionCount; // берем текущий ID
        transactionCount += 1;   // увеличиваем счетчик

        Transaction storage txn = transactions[txId];

        txn.target = target; // куда будем делать вызов
        txn.callData = callData; // какие данные передаем
        txn.executeTime = block.timestamp + delay; // когда можно выполнить
        txn.queued = true; // помечаем как в очереди
        txn.executed = false; // еще не выполнена

        emit TransactionQueued(txId, target, callData, txn.executeTime);
    }

    // выполнить транзакцию (если прошло время)
    function executeTransaction(uint256 txId) external returns (bool success) {

        Transaction storage txn = transactions[txId];

        require(txn.queued, "NOT_QUEUED"); // должна быть в очереди
        require(!txn.executed, "ALREADY_EXECUTED"); // не должна быть выполнена
        require(block.timestamp >= txn.executeTime, "TOO_EARLY"); // время должно пройти

        txn.executed = true; // помечаем как выполненную

        // вызываем контракт через low-level call
        (success, ) = txn.target.call(txn.callData);

        require(success, "CALL_FAILED"); // если вызов не удался — ошибка

        emit TransactionExecuted(txId, txn.target, txn.callData, success);
    }

    // получить информацию о транзакции
    function getTransaction(uint256 txId)
        external
        view
        returns (
            address target,
            bytes memory callData,
            uint256 executeTime,
            bool queued,
            bool executed
        )
    {
        Transaction storage txn = transactions[txId];

        return (
            txn.target,
            txn.callData,
            txn.executeTime,
            txn.queued,
            txn.executed
        );
    }

    // проверить — можно ли уже выполнить транзакцию
    function isReady(uint256 txId) external view returns (bool) {
        Transaction storage txn = transactions[txId];

        return txn.queued &&
               !txn.executed &&
               block.timestamp >= txn.executeTime;
    }

    // обновить governance адрес
    function updateGovernance(address newGovernance) external {

        // может вызвать либо текущий governance, либо изначальный
        require(
            msg.sender == governance || msg.sender == _initialGovernance,
            "UNAUTHORIZED"
        );

        require(newGovernance != address(0), "ZERO_GOVERNANCE");

        governance = newGovernance;
    }
}