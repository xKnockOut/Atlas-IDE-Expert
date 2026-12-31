/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.DataBindings: Datentypen und die Schnittstelle der Logik,
/// über die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.DataBindings (#3093): Datentypen und die Schnittstelle der Logik, über
/// die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.DataBindings;

interface

type
{$SCOPEDENUMS ON}
  TAtlasBindingFinding = (None, NoDataSource, FieldMissing);
{$SCOPEDENUMS OFF}

  TAtlasBindingObject = record
    /// <summary>Formular oder Datenmodul, in dem das Objekt liegt.</summary>
    Module: string;
    Name: string;
    ClassName: string;
    Connection: string;
    SQLConnection: string;
    DataSet: string;
    /// <summary>Name des Providers (Text-Eigenschaft eines ClientDataSet).</summary>
    ProviderName: string;
    MasterSource: string;
    DataSource: string;
    ListSource: string;
    DataField: string;
    ListField: string;
    KeyField: string;
    /// <summary>Persistente Felder einer Datenmenge; leer = unbekannt.</summary>
    Fields: TArray<string>;
  end;

  TAtlasBindingNode = record
    /// <summary>„Modul.Name“; eindeutig über alle Module.</summary>
    Id: string;
    /// <summary>Name, aus einem anderen Modul „Modul.Name“.</summary>
    Caption: string;
    Module: string;
    Name: string;
    ClassName: string;
    /// <summary>DataField bzw. ListField; leer ohne.</summary>
    Field: string;
    Finding: TAtlasBindingFinding;
    /// <summary>Fehlendes Feld bei FieldMissing, DataField bei NoDataSource.</summary>
    MissingField: string;
    /// <summary>Datenmenge, in der das Feld fehlt.</summary>
    DataSet: string;
  end;

  TAtlasBindingCrumb = record
    Level: Integer;
    /// <summary>Gezeigtes Objekt der Stufe: die Auswahl oder das erste Objekt auf ihrem Weg.</summary>
    Head: TAtlasBindingNode;
    /// <summary>Alle Objekte der Stufe im Konstrukt, Head eingeschlossen.</summary>
    Members: TArray<TAtlasBindingNode>;
    /// <summary>Objekte der Stufe auf dem Weg der Auswahl.</summary>
    OnPath: Integer;
    /// <summary>Head ist die Auswahl.</summary>
    Selected: Boolean;
    /// <summary>Sammelglied: mehrere Objekte auf dem Weg, die Auswahl nicht darunter.</summary>
    Many: Boolean;
    /// <summary>Gemeinsame Klasse der Objekte auf dem Weg; leer bei verschiedenen.</summary>
    CommonClass: string;
  end;

  TAtlasBindingTrail = record
    Crumbs: TArray<TAtlasBindingCrumb>;
    /// <summary>Objekte im Konstrukt: 0 = Auswahl unbekannt, 1 = keine Verbindungen.</summary>
    Size: Integer;
    /// <summary>Die Auswahl selbst (Befund für den Hinweis).</summary>
    Selected: TAtlasBindingNode;
  end;

  /// <summary>Logik von TAtlasDataBindings für das Hosting.</summary>
  IAtlasDataBindings = interface
    /// <summary>Glieder zur Auswahl ASelected (Name im Modul AModule) über alle Objekte AAll.</summary>
    ['{A697266C-17DE-46F9-8CA4-3728061DD36E}']
    function Trail(const AAll: TArray<TAtlasBindingObject>; const AModule, ASelected: string)
      : TAtlasBindingTrail;
    /// <summary>Kennung der Objekte und ihrer Verweise, um Änderungen zu erkennen.</summary>
    function Signature(const AAll: TArray<TAtlasBindingObject>): string;
  end;

implementation

end.
