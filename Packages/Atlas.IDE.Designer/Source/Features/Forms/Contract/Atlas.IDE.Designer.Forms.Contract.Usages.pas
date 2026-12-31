/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Usages: Datentypen und die Schnittstelle der Logik, über die
/// das Hosting rechnet (#3093).</summary>
/// <remarks>Die Shell reicht die Logik über TAtlasModelLogic (Atlas.IDE.Designer.Forms.Hosting.ModelLogic) an das
/// Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Usages;

interface

uses
  System.Classes;

type
{$SCOPEDENUMS ON}
  TAtlasUsageKind = (Reads, Writes, Passes, Event);
  TAtlasUsageScope = (UnitOnly, Project, ProjectGroup);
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

  /// <summary>Zugriffe mit derselben Überschrift („Komponente · Datei · Methode“), nach Zeilen geordnet.</summary>
  TAtlasUsageGroup = record
    Caption: string;
    FileName: string;
    Usages: TArray<TAtlasUsage>;
  end;

  /// <summary>Wörter des Zählers in der Sprache der Oberfläche; die Formen für mehrere enthalten %d.</summary>
  TAtlasUsageWords = record
    /// <summary>Weder Verwendung noch Ereignis noch Bindung.</summary>
    Nothing: string;
    UsageOne: string;
    UsageMany: string;
    EventOne: string;
    EventMany: string;
    BindingOne: string;
    BindingMany: string;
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
    /// <summary>Schlüssel der Auswahl aus Unit-Datei AUnitFile und Komponente AComponent.</summary>
    class function KeyOf(const AUnitFile, AComponent: string): string; static;
    /// <summary>Auswahl AKey zur Zeit ANow gesehen; True, wenn jetzt zu fragen ist (merkt sie als gefragt).</summary>
    function Ask(const AKey: string; ANow: UInt64): Boolean;
    /// <summary>Unit der gefragten Auswahl.</summary>
    function AskedUnit: string;
    /// <summary>Vergisst die beobachtete und die gefragte Auswahl.</summary>
    procedure Clear;
  end;

  /// <summary>Logik von TAtlasDesignerUsages für das Hosting.</summary>
  IAtlasDesignerUsages = interface
    ['{C767718C-17B4-407A-9BB3-F06236E0D294}']
    /// <summary>Art des Zugriffs auf den Namen, der in ALine an ACharacter (0-basiert) beginnt.</summary>
    function KindAt(const ALine: string; ACharacter: Integer): TAtlasUsageKind;
    /// <summary>Zeile (0-basiert) der Felddeklaration AName in der Klasse AClassName; -1 ohne. ACharacter: Beginn des
    /// Namens (0-basiert).</summary>
    function FieldLine(const ALines: TArray<string>; const AClassName, AName: string;
      out ACharacter: Integer): Integer;
    /// <summary>Zeile (0-basiert) von „procedure AClassName.AMethod“ im Implementierungsteil; -1 ohne.</summary>
    function HandlerLine(const ALines: TArray<string>; const AClassName, AMethod: string): Integer;
    /// <summary>Gehört AFileName zum Bereich? AProjectFiles: Dateien des aktiven Projekts.</summary>
    function InScope(AScope: TAtlasUsageScope; const AFileName, AFormUnit: string;
      const AProjectFiles: TArray<string>): Boolean;
    /// <summary>Bindungen aus der DFM: Eigenschaften von ARoot und seinen Komponenten, die auf ATarget zeigen
    /// („Panel1.PopupMenu“, „Form1.Menu“); nur Eigenschaften, die direkt ein Feld lesen.</summary>
    function Bindings(ARoot, ATarget: TComponent): TArray<string>;
    /// <summary>Suchbereich aus dem Wert der Einstellung; AUnitKey und AGroupKey: Werte für Unit bzw. Projektgruppe,
    /// alles andere ist Projekt.</summary>
    function ScopeOf(const AValue, AUnitKey, AGroupKey: string): TAtlasUsageScope;
    /// <summary>Zahl der Dateien aus AFiles im Bereich (je Fundort ein Eintrag).</summary>
    function CountInScope(AScope: TAtlasUsageScope; const AFiles: TArray<string>; const AFormUnit: string;
      const AProjectFiles: TArray<string>): Integer;
    /// <summary>Zugriff auf AComponent am Fundort ALine, ACharacter (0-basiert) der Datei AFileName mit den Zeilen
    /// ALines.</summary>
    function UsageAt(const AComponent, AFileName: string; const ALines: TArray<string>;
      ALine, ACharacter: Integer): TAtlasUsage;
    /// <summary>Gruppen je Komponente, Unit und Methode, geordnet; AOutside steht in der Überschrift für Fundorte
    /// außerhalb einer Methode.</summary>
    function Groups(const AUsages: TArray<TAtlasUsage>; const AOutside: string): TArray<TAtlasUsageGroup>;
    /// <summary>Methode aus „OnClick = Klick“.</summary>
    function HandlerOf(const AEvent: string): string;
    /// <summary>Bindende Komponente aus „Panel1.PopupMenu“.</summary>
    function BindingOwner(const ABinding: string): string;
    /// <summary>„1 Verwendung, 2 Ereignisse, 3 Bindungen“; Ereignisse und Bindungen nur, wenn es welche gibt.</summary>
    function CountText(AUsages, AEvents, ABindings: Integer; const AWords: TAtlasUsageWords): string;
  end;

implementation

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
