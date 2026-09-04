class MiniTalent {
  final int talentID;
  final String talentName;
  final int price;

  MiniTalent({required this.talentID, required this.talentName,required this.price});

  Map<String, dynamic> toJSON() {
    return {"id": talentID, "name": talentName,"price": price};
  }
}
