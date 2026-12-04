unit Atlas.IDE.Designer.Forms.Contract.Usages;

// Vertrag zu Atlas.IDE.Designer.Forms.Usages (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

uses
  System.Classes;

type
{$SCOPEDENUMS ON}
  TAtlasUsageKind = (Reads, Writes, Passes, Event);
  TAtlasUsageScope = (UnitOnly, Project, ProjectGroup);
  /// <summary>Wortform eines Zählers: keiner, einer, mehrere.</summary>
  TAtlasUsageForm = (None, One, Many);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Zugriff auf eine Komponente im Code; Line und Character 0-basiert.</summary>
  TAtlasUsage = record
    Component: string;
    FileName: string;
    Line: Integer;
    Character: Integer;
    Kind: TAtlasUsageKind;
    /// <summary>Methode, in der die Zeile liegt; '' außerhalb.</summary>
    Method: string;
    Preview: string;
  end;

  /// <summary>Entprellte Auswahl des Zählers: erst fragen, wenn dieselbe Auswahl cDebounceMs steht, und je
  /// Auswahl nur einmal.</summary>
  TAtlasUsageWatch = record
  public const
    cDebounceMs = 400;
  public
    /// <summary>Zuletzt gesehene Auswahl („Unit|Komponente“) und seit wann.</summary>
    Watched: string;
    Since: UInt64;
    /// <summary>Auswahl, für die der Zähler gefragt ist bzw. steht.</summary>
    Asked: string;
    class function KeyOf(const AUnitFile, AComponent: string): string; static;
    /// <summary>Auswahl AKey zur Zeit ANow gesehen; True, wenn jetzt zu fragen ist (merkt sie als gefragt).</summary>
    function Ask(const AKey: string; ANow: UInt64): Boolean;
    /// <summary>Unit der gefragten Auswahl.</summary>
    function AskedUnit: string;
    procedure Clear;
  end;

  /// <summary>Logik von TAtlasDesignerUsages für das Hosting.</summary>
  IAtlasDesignerUsages = interface
    ['{C767718C-17B4-407A-9BB3-F06236E0D294}']
    function KindAt(const ALine: string; ACharacter: Integer): TAtlasUsageKind;
    function FieldLine(const ALines: TArray<string>; const AClassName, AName: string;
      out ACharacter: Integer): Integer;
    function HandlerLine(const ALines: TArray<string>; const AClassName, AMethod: string): Integer;
    function InScope(AScope: TAtlasUsageScope; const AFileName, AFormUnit: string;
      const AProjectFiles: TArray<string>): Boolean;
    function Sorted(const AUsages: TArray<TAtlasUsage>): TArray<TAtlasUsage>;
    function Bindings(ARoot, ATarget: TComponent): TArray<string>;
    function ScopeOf(const AValue, AUnitKey, AGroupKey: string): TAtlasUsageScope;
    function CountInScope(AScope: TAtlasUsageScope; const AFiles: TArray<string>; const AFormUnit: string;
      const AProjectFiles: TArray<string>): Integer;
    function GroupCaption(const AUsage: TAtlasUsage; const AOutside: string): string;
    function HandlerOf(const AEvent: string): string;
    function BindingOwner(const ABinding: string): string;
    function FormOf(ACount: Integer): TAtlasUsageForm;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Defaults,
  System.Generics.Collections,
  System.TypInfo;

const
  /// <summary>Trenner zwischen Unit-Datei und Komponente im Schlüssel einer Anfrage.</summary>
  cKeySeparator = '|';

{ TAtlasUsageWatch }

class function TAtlasUsageWatch.KeyOf(const AUnitFile, AComponent: string): string;
begin
  Result := AUnitFile + cKeySeparator + AComponent;
end;

function TAtlasUsageWatch.Ask(const AKey: string; ANow: UInt64): Boolean;
begin
  Result := False;
  if AKey <> Watched then
  begin
    Watched := AKey;
    Since := ANow;
  end
  else if (Asked <> AKey) and (ANow - Since >= cDebounceMs) then
  begin
    Asked := AKey;
    Result := True;
  end;
end;

function TAtlasUsageWatch.AskedUnit: string;
begin
  Result := Copy(Asked, 1, Pos(cKeySeparator, Asked) - 1);
end;

procedure TAtlasUsageWatch.Clear;
begin
  Watched := '';
  Asked := '';
end;

end.
