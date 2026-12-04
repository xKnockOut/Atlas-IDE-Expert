unit Atlas.IDE.Designer.Forms.Contract.NearAlign;

// Vertrag zu Atlas.IDE.Designer.Forms.NearAlign (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

uses
  System.Types,
  System.Generics.Collections;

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
    function Offset: Integer;
  end;

  /// <summary>Logik von TAtlasNearAlign für das Hosting.</summary>
  IAtlasNearAlign = interface
    ['{D973BE2A-CD3E-4EE6-89E1-86C47B26C5E9}']
    function EdgeName(AEdge: TAtlasEdge): string;
    function KeyOf(const AName: string; AEdge: TAtlasEdge): string;
    function Find(const AItems: TArray<TAtlasAlignItem>; ATolerance: Integer; ABaseline: Boolean;
      const AExceptions: TArray<string>): TArray<TAtlasNearFinding>;
    function FixAll(const AItems: TArray<TAtlasAlignItem>;
      const AFindings: TArray<TAtlasNearFinding>): TArray<TRect>;
  end;

  /// <summary>Freigegebene Ausnahmen der Fast-Bündig-Prüfung je Formular mit Speicherform als JSON.</summary>
  IAtlasNearExceptions = interface
    ['{7897DA19-FD53-45B6-AD2C-AB64811156E8}']
    function Keys(const AForm: string): TArray<string>;
    procedure Add(const AForm: string; const AKeys: TArray<string>);
    function RemoveNames(const AForm: string; const ANames: TArray<string>): Integer;
    function ToJson: string;
    function LoadJson(const AText: string): Boolean;
    function GetChanged: Boolean;
    procedure SetChanged(const AValue: Boolean);
    property Changed: Boolean read GetChanged write SetChanged;
  end;

  /// <summary>Legt Ausnahmelisten der Fast-Bündig-Prüfung an.</summary>
  IAtlasNearExceptionStores = interface
    ['{66633AAF-8C77-4F51-AC88-08DBCF92FDB9}']
    function New: IAtlasNearExceptions;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.JSON;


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
