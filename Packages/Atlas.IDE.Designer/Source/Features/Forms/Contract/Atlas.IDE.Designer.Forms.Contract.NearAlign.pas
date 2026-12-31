/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.NearAlign: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet (#3093).</summary>
/// <remarks>Die Shell reicht die Logik über TAtlasToolLogic (Atlas.IDE.Designer.Forms.Hosting.ToolLogic) an das
/// Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.NearAlign;

interface

uses
  System.Types;

type
{$SCOPEDENUMS ON}
  TAtlasEdge = (Left, Top, Right, Bottom, Baseline);
{$SCOPEDENUMS OFF}

  TAtlasAlignItem = record
    Name: string;
    Bounds: TRect;
    /// <summary>Grundlinie im Parent; -1 ohne Text.</summary>
    Baseline: Integer;
    /// <summary>Nicht vergleichen (Align, Klasse auf der Ausnahmeliste).</summary>
    Skip: Boolean;
    /// <summary>Steuerelement AName mit Lage ABounds und Grundlinie ABaseline.</summary>
    class function Create(const AName: string; const ABounds: TRect; ABaseline: Integer;
      ASkip: Boolean): TAtlasAlignItem; static;
  end;

  TAtlasNearFinding = record
    /// <summary>Index in der Liste der Steuerelemente.</summary>
    Item: Integer;
    Edge: TAtlasEdge;
    Value: Integer;
    /// <summary>Bezugsflucht.</summary>
    Target: Integer;
    /// <summary>Verschiebung vom Wert zur Bezugsflucht (Target - Value).</summary>
    function Offset: Integer;
  end;

  /// <summary>Logik von TAtlasNearAlign für das Hosting.</summary>
  IAtlasNearAlign = interface
    ['{D973BE2A-CD3E-4EE6-89E1-86C47B26C5E9}']
    /// <summary>Name der Kante AEdge.</summary>
    function EdgeName(AEdge: TAtlasEdge): string;
    /// <summary>Schlüssel der Ausnahme: „Name.kante“.</summary>
    function KeyOf(const AName: string; AEdge: TAtlasEdge): string;
    /// <summary>Fast bündige Kanten; ABaseline: auch Grundlinien.</summary>
    function Find(const AItems: TArray<TAtlasAlignItem>; ATolerance: Integer; ABaseline: Boolean;
      const AExceptions: TArray<string>): TArray<TAtlasNearFinding>;
    /// <summary>Neue Lage aller Steuerelemente nach AFindings.</summary>
    function FixAll(const AItems: TArray<TAtlasAlignItem>;
      const AFindings: TArray<TAtlasNearFinding>): TArray<TRect>;
  end;

  /// <summary>Freigegebene Ausnahmen der Fast-Bündig-Prüfung je Formular mit Speicherform als JSON.</summary>
  IAtlasNearExceptions = interface
    ['{7897DA19-FD53-45B6-AD2C-AB64811156E8}']
    /// <summary>Schlüssel der Ausnahmen des Formulars AForm.</summary>
    function Keys(const AForm: string): TArray<string>;
    /// <summary>Schlüssel hinzufügen; doppelte zählen einmal.</summary>
    procedure Add(const AForm: string; const AKeys: TArray<string>);
    /// <summary>Alle Schlüssel zu einem der Namen („Name“ und „Name.…“) entfernen; Anzahl entfernter.</summary>
    function RemoveNames(const AForm: string; const ANames: TArray<string>): Integer;
    /// <summary>Nimmt die Schlüssel der Komponente AOld („Name“ und „Name.…“) mit auf den neuen Namen ANew.</summary>
    procedure RenameName(const AForm, AOld, ANew: string);
    /// <summary>Ausnahmen als JSON.</summary>
    function ToJson: string;
    /// <summary>Ersetzt den Inhalt; False bei unbrauchbarem Text (Inhalt dann leer).</summary>
    function LoadJson(const AText: string): Boolean;
    /// <summary>Lesezugriff auf Changed.</summary>
    function GetChanged: Boolean;
    /// <summary>Schreibzugriff auf Changed.</summary>
    procedure SetChanged(const AValue: Boolean);
    /// <summary>Wurden die Ausnahmen seit dem letzten Speichern geändert?</summary>
    property Changed: Boolean read GetChanged write SetChanged;
  end;

  /// <summary>Legt Ausnahmelisten der Fast-Bündig-Prüfung an.</summary>
  IAtlasNearExceptionStores = interface
    ['{66633AAF-8C77-4F51-AC88-08DBCF92FDB9}']
    /// <summary>Neue, leere Liste der Ausnahmen.</summary>
    function New: IAtlasNearExceptions;
  end;

implementation

{ TAtlasAlignItem }

class function TAtlasAlignItem.Create(const AName: string; const ABounds: TRect; ABaseline: Integer;
  ASkip: Boolean): TAtlasAlignItem;
begin
  Result.Name := AName;
  Result.Bounds := ABounds;
  Result.Baseline := ABaseline;
  Result.Skip := ASkip;
end;

{ TAtlasNearFinding }

function TAtlasNearFinding.Offset: Integer;
begin
  Result := Target - Value;
end;

end.
