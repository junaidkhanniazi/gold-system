class Branch {
  final int? id;
  final int? serverId;
  final String? uuid;
  final String name;
  final String? phone;
  final String? address;
  final String? code;
  final bool isDefault;
  final int isSynced;

  Branch({
    this.id,
    this.serverId,
    this.uuid,
    required this.name,
    this.phone,
    this.address,
    this.code,
    this.isDefault = false,
    this.isSynced = 0,
  });

  factory Branch.fromJson(Map<String, dynamic> json) {
    return Branch(
      id: json['id'] is int ? json['id'] as int : int.tryParse('${json['id'] ?? ''}'),
      serverId: json['id'] is int ? json['id'] as int : int.tryParse('${json['id'] ?? ''}'),
      uuid: json['uuid']?.toString(),
      name: (json['name'] ?? '').toString(),
      phone: json['phone']?.toString(),
      address: json['address']?.toString(),
      code: json['code']?.toString(),
      isDefault: json['isDefault'] == true || json['isDefault'] == 1,
      isSynced: 1,
    );
  }

  Map<String, dynamic> toJson() => {
        if (uuid != null) 'uuid': uuid,
        'name': name,
        if (phone != null) 'phone': phone,
        if (address != null) 'address': address,
        if (code != null) 'code': code,
      };

  Branch copyWith({
    int? id,
    int? serverId,
    String? uuid,
    String? name,
    String? phone,
    String? address,
    String? code,
    bool? isDefault,
    int? isSynced,
  }) {
    return Branch(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      uuid: uuid ?? this.uuid,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      code: code ?? this.code,
      isDefault: isDefault ?? this.isDefault,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}

class BranchLimits {
  final bool hasMultiBranch;
  final int maxBranches;
  final int used;
  final bool canCreate;

  /// Slots paid for on top of the free main branch.
  final int paidSlots;

  /// Purchases still waiting on the admin's approval.
  final int pendingPurchases;

  /// Branches the owner may actually have right now: 1 + paidSlots, capped by
  /// [maxBranches].
  final int entitled;

  /// One-time setup charge for one more branch.
  final num setupFee;

  /// There is room under the plan cap for another paid slot.
  final bool canPurchase;

  const BranchLimits({
    this.hasMultiBranch = false,
    this.maxBranches = 1,
    this.used = 1,
    this.canCreate = false,
    this.paidSlots = 0,
    this.pendingPurchases = 0,
    this.entitled = 1,
    this.setupFee = 5000,
    this.canPurchase = false,
  });

  factory BranchLimits.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const BranchLimits();
    return BranchLimits(
      hasMultiBranch: json['hasMultiBranch'] == true,
      maxBranches: int.tryParse('${json['maxBranches'] ?? 1}') ?? 1,
      used: int.tryParse('${json['used'] ?? 1}') ?? 1,
      canCreate: json['canCreate'] == true,
      paidSlots: int.tryParse('${json['paidSlots'] ?? 0}') ?? 0,
      pendingPurchases: int.tryParse('${json['pendingPurchases'] ?? 0}') ?? 0,
      entitled: int.tryParse('${json['entitled'] ?? 1}') ?? 1,
      setupFee: num.tryParse('${json['setupFee'] ?? 5000}') ?? 5000,
      canPurchase: json['canPurchase'] == true,
    );
  }
}

/// One paid branch slot the owner requested. Unlocks a branch once the admin
/// confirms the payment.
class BranchPurchase {
  final int id;
  final num amount;
  final String status; // Pending | Approved | Rejected
  final String? branchName;
  final String? paymentProof;
  final String? note;
  final DateTime? createdOn;

  const BranchPurchase({
    required this.id,
    required this.amount,
    required this.status,
    this.branchName,
    this.paymentProof,
    this.note,
    this.createdOn,
  });

  factory BranchPurchase.fromJson(Map<String, dynamic> json) {
    return BranchPurchase(
      id: int.tryParse('${json['id'] ?? 0}') ?? 0,
      amount: num.tryParse('${json['amount'] ?? 0}') ?? 0,
      status: (json['status'] ?? 'Pending').toString(),
      branchName: json['branchName']?.toString(),
      paymentProof: json['paymentProof']?.toString(),
      note: json['note']?.toString(),
      createdOn: DateTime.tryParse('${json['createdOn'] ?? ''}'),
    );
  }
}
