class Response {
  String? esito;
  String? messaggio;
  List<Medico>? medici;

  Response({this.esito, this.messaggio, this.medici});

  Response.fromJson(Map<String, dynamic> json) {
    esito = json['esito'];
    messaggio = json['messaggio'];
    if (json['medici'] != null) {
      medici = <Medico>[];
      json['medici'].forEach((v) {
        medici!.add(Medico.fromJson(v));
      });
    }
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = Map<String, dynamic>();
    data['esito'] = this.esito;
    data['messaggio'] = this.messaggio;
    if (this.medici != null) {
      data['medici'] = this.medici!.map((v) => v.toJson()).toList();
    }
    return data;
  }
}

class Medico {
  String? nome;
  String? cognome;
  String? tipologia;
  String? ambito;
  String? codiceRegionale;
  String? scelteDisponibili;
  String? id;
  List<Ambulatori>? ambulatori;

  Medico(
      {this.nome,
      this.cognome,
      this.tipologia,
      this.ambito,
      this.codiceRegionale,
      this.scelteDisponibili,
      this.id,
      this.ambulatori});

  Medico.fromJson(Map<String, dynamic> json) {
    nome = json['nome'];
    cognome = json['cognome'];
    tipologia = json['tipologia'];
    ambito = json['ambito'];
    codiceRegionale = json['codice_regionale'];
    scelteDisponibili = json['scelte_disponibili'];
    id = json['id'];
    if (json['ambulatori'] != null) {
      ambulatori = <Ambulatori>[];
      json['ambulatori'].forEach((v) {
        ambulatori!.add(Ambulatori.fromJson(v));
      });
    }
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = Map<String, dynamic>();
    data['nome'] = this.nome;
    data['cognome'] = this.cognome;
    data['tipologia'] = this.tipologia;
    data['ambito'] = this.ambito;
    data['codice_regionale'] = this.codiceRegionale;
    data['scelte_disponibili'] = this.scelteDisponibili;
    data['id'] = this.id;
    if (this.ambulatori != null) {
      data['ambulatori'] = this.ambulatori!.map((v) => v.toJson()).toList();
    }
    return data;
  }
}

class Ambulatori {
  String? orario;
  String? telefono;
  String? segreteria;
  String? comune;
  String? ubicazione;
  String? principale;

  Ambulatori(
      {this.orario,
      this.telefono,
      this.segreteria,
      this.comune,
      this.ubicazione,
      this.principale});

  Ambulatori.fromJson(Map<String, dynamic> json) {
    orario = json['orario'];
    telefono = json['telefono'];
    segreteria = json['segreteria'];
    comune = json['comune'];
    ubicazione = json['ubicazione'];
    principale = json['principale'];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = Map<String, dynamic>();
    data['orario'] = this.orario;
    data['telefono'] = this.telefono;
    data['segreteria'] = this.segreteria;
    data['comune'] = this.comune;
    data['ubicazione'] = this.ubicazione;
    data['principale'] = this.principale;
    return data;
  }
}
