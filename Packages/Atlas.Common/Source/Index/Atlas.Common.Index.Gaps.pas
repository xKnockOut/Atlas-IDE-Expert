/// <summary>Gründe für Lücken im Symbolindex (#2993): warum eine Unit aus einer uses-Liste fehlt oder nur lückenhaft
/// gelesen wurde.</summary>
/// <remarks>
/// Lücken im Symbolindex (#2993): Warum eine Unit aus einer uses-Liste im Index fehlt oder nur lückenhaft gelesen
/// wurde. Viele Prüfregeln schweigen, solange eine Unit aus uses nicht im Index steht; ohne den Grund ist das
/// unsichtbar. Der Builder (Atlas.Common.Index.Builder) trägt den Grund beim Fehlschlag ein, der Index hält die
/// Einträge so lange wie sich selbst (TSymbolIndex implementiert IIndexGaps), und Atlas.Common.Index.Coverage
/// wertet sie zusammen mit den uses-Listen aus.
///
/// Die Gründe:
/// - NotOnPaths: keine .pas-Datei auf den Such- und Bibliothekspfaden.
/// - CompiledOnly: nur kompiliert vorhanden (.dcu), Detail nennt die Endung.
/// - Excluded: die Datei ist da, steht aber unter index.exclude, Detail nennt das Muster.
/// - ParseError: die Unit steht im Index, ließ sich aber nicht fehlerfrei lesen (Zeile des ersten Fehlers) oder
///   nicht öffnen (Zeile 0).
/// - InactiveBranch: wird nur in einem inaktiven {$IFDEF}-Zweig eingebunden; der Builder folgt ihr nicht.
/// - Building: der Aufbau läuft noch, die Unit kann noch dazukommen.
///
/// Welcher Grund gilt, wenn der Auflöser nichts findet, entscheidet die Probe (TUnitGapProbe), die der Host dem
/// Builder gibt; ohne sie gilt NotOnPaths.</remarks>
unit Atlas.Common.Index.Gaps;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
{$SCOPEDENUMS ON}
  TIndexGapReason = (NotOnPaths, CompiledOnly, Excluded, ParseError, InactiveBranch, Building);
{$SCOPEDENUMS OFF}

  TIndexGap = record
    UnitName: string;
    Reason: TIndexGapReason;
    /// <summary>Ergänzung zum Grund: Endung bei CompiledOnly (.dcu), Muster bei Excluded; sonst ''.</summary>
    Detail: string;
    /// <summary>Zeile (ab 1) des ersten Parserfehlers bei ParseError; 0 ohne Angabe.</summary>
    Line: Integer;
    /// <summary>Lücke der Unit AUnitName mit Grund AReason, Ergänzung ADetail und Zeile ALine des
    /// Parserfehlers.</summary>
    class function Make(const AUnitName: string; AReason: TIndexGapReason; const ADetail: string = '';
      ALine: Integer = 0): TIndexGap; static;
  end;

  /// <summary>Ordnet eine Unit, die der Auflöser nicht liefert, einem Grund zu (nur .dcu da, ausgeschlossen, sonst
  /// nicht auf den Pfaden). Läuft nur, wenn der Builder eine Unit nicht findet; aus mehreren Threads aufrufbar.
  /// </summary>
  TUnitGapProbe = reference to function(const AUnitName: string): TIndexGap;

  /// <summary>Gründe, warum Units im Index fehlen; threadsicher.</summary>
  IIndexGaps = interface
    ['{7B3E91A4-5C2D-4F68-9A1E-D4B80C6F2E37}']
    /// <summary>Trägt AGap ein; ein früherer Eintrag derselben Unit wird ersetzt.</summary>
    procedure Note(const AGap: TIndexGap);
    /// <summary>Eintrag zur Unit AUnitName (ohne Groß-/Kleinschreibung); False ohne.</summary>
    function TryGet(const AUnitName: string; out AGap: TIndexGap): Boolean;
    /// <summary>Vergisst den Eintrag zur Unit, z. B. wenn sie inzwischen im Index steht.</summary>
    procedure Forget(const AUnitName: string);
    /// <summary>Vergisst alle Einträge.</summary>
    procedure Clear;
    /// <summary>Alle Einträge, nach Unit-Namen sortiert.</summary>
    function All: TArray<TIndexGap>;
    /// <summary>Ein Aufbau beginnt bzw. endet (mehrere Projekte einer Gruppe teilen den Index und bauen
    /// gleichzeitig auf): Solange einer läuft, kann eine fehlende Unit noch kommen.</summary>
    procedure BeginBuild;
    /// <summary>Ein Aufbau aus BeginBuild ist zu Ende.</summary>
    procedure EndBuild;
    /// <summary>Mindestens ein Aufbau läuft.</summary>
    function Building: Boolean;
  end;

  TIndexGaps = class(TInterfacedObject, IIndexGaps)
  private
    FGaps: TDictionary<string, TIndexGap>;
    FLock: TObject;
    FBuilds: Integer;
  public
    /// <summary>Ohne Einträge und ohne laufenden Aufbau.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Note(const AGap: TIndexGap);
    /// <inheritdoc/>
    function TryGet(const AUnitName: string; out AGap: TIndexGap): Boolean;
    /// <inheritdoc/>
    procedure Forget(const AUnitName: string);
    /// <inheritdoc/>
    procedure Clear;
    /// <inheritdoc/>
    function All: TArray<TIndexGap>;
    /// <inheritdoc/>
    procedure BeginBuild;
    /// <inheritdoc/>
    procedure EndBuild;
    /// <inheritdoc/>
    function Building: Boolean;
  end;

implementation

uses
  System.Generics.Defaults;

{ TIndexGap }

class function TIndexGap.Make(const AUnitName: string; AReason: TIndexGapReason; const ADetail: string;
  ALine: Integer): TIndexGap;
begin
  Result := Default(TIndexGap);
  Result.UnitName := AUnitName;
  Result.Reason := AReason;
  Result.Detail := ADetail;
  Result.Line := ALine;
end;

{ TIndexGaps }

constructor TIndexGaps.Create;
begin
  inherited Create;
  FGaps := TDictionary<string, TIndexGap>.Create;
  FLock := TObject.Create;
end;

destructor TIndexGaps.Destroy;
begin
  FLock.Free;
  FGaps.Free;
  inherited;
end;

procedure TIndexGaps.Note(const AGap: TIndexGap);
begin
  System.TMonitor.Enter(FLock);
  try
    FGaps.AddOrSetValue(UpperCase(AGap.UnitName), AGap);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TIndexGaps.TryGet(const AUnitName: string; out AGap: TIndexGap): Boolean;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FGaps.TryGetValue(UpperCase(AUnitName), AGap);
    if not Result then
    begin
      AGap := Default(TIndexGap);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TIndexGaps.Forget(const AUnitName: string);
begin
  System.TMonitor.Enter(FLock);
  try
    FGaps.Remove(UpperCase(AUnitName));
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TIndexGaps.Clear;
begin
  System.TMonitor.Enter(FLock);
  try
    FGaps.Clear;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TIndexGaps.All: TArray<TIndexGap>;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FGaps.Values.ToArray;
  finally
    System.TMonitor.Exit(FLock);
  end;
  TArray.Sort<TIndexGap>(Result, TComparer<TIndexGap>.Construct(
    function(const ALeft, ARight: TIndexGap): Integer
    begin
      Result := CompareText(ALeft.UnitName, ARight.UnitName);
    end));
end;

procedure TIndexGaps.BeginBuild;
begin
  System.TMonitor.Enter(FLock);
  try
    Inc(FBuilds);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TIndexGaps.EndBuild;
begin
  System.TMonitor.Enter(FLock);
  try
    if FBuilds > 0 then
    begin
      Dec(FBuilds);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TIndexGaps.Building: Boolean;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FBuilds > 0;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

end.
