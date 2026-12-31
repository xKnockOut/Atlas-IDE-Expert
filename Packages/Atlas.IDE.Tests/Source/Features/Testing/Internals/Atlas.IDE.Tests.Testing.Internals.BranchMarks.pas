/// <summary>Zweigabdeckung als Marken der gemeinsamen Rinne: Zweigziele vom Server und Abdeckung aus dem
/// Bericht.</summary>
/// <remarks>
/// Zweigabdeckung in der Rinne (#2617), Marken für die gemeinsame Rinne (IAtlasTestsBranchMarks; die Shell zeichnet
/// sie neben dem Zeilenbalken der Testabdeckung):
/// - Fragen: Der Takt der Rinne meldet den oberen Editor. Nach einer Tipp-Pause fragt die Schicht den laufenden Server
///   im Hintergrund nach den Zweigzielen der Unit (atlas.server.branches), nur wenn tests.coverage.branches an ist,
///   ein Bericht geladen ist und er die Datei kennt. Ohne laufenden Server versucht sie es später erneut.
/// - Ableiten: Aus den Zweigzielen und den Zeilen des geladenen Berichts (Testing.Internals.CoverageMarks)
///   bestimmt Atlas.IDE.Tests.Testing.Internals.Branches, welche Seite einer Bedingung nie lief; ein neuer Bericht
/// (Version) oder
///   eine neue Antwort rechnet neu und zeichnet die Rinne neu.
/// - Tooltip: Seite der Bedingung, die nie lief, Hinweis auf den Zeilenbericht und wie bei der Zeilenabdeckung die
///   Warnung, wenn die Quelle nach dem Bericht gespeichert wurde.
/// Zeilen mit Zielen in derselben Zeile wie die Bedingung bleiben ohne Marke. Abschaltbar über
/// tests.coverage.branches (und tests.coverage). Nur im Hauptthread; Antworten des Servers erreichen das Objekt nur,
/// solange das Modul es hält (Scope von RunServerCommandAsync).</remarks>
unit Atlas.IDE.Tests.Testing.Internals.BranchMarks;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Contract.Marks,
  Atlas.IDE.Tests.Testing.Internals.Branches;

type
  /// <summary>Scope des Moduls für Serveranfragen; nil, solange es nicht angemeldet ist.</summary>
  TAtlasBranchScopeFunc = reference to function: IAtlasModuleScope;

  TAtlasTestsBranchMarks = class(TInterfacedObject, IAtlasTestsBranchMarks)
  private type
    /// <summary>Antwort des Servers für eine Datei und die Lücken, die sich daraus mit dem Bericht ergeben.</summary>
    TShown = record
      FileName: string;
      Points: TArray<TAtlasBranchPoint>;
      Gaps: TArray<TAtlasBranchGap>;
      /// <summary>Version des Berichts, aus dem Gaps stammt.</summary>
      Version: Integer;
    end;
  private const
    cQuietMs = 800;
    cRetryMs = 5000;
    cTimeoutMs = 20000;
  private
    FScopeOf: TAtlasBranchScopeFunc;
    /// <summary>Zählt jede Anfrage: eine ältere Antwort zählt nicht mehr.</summary>
    FGeneration: Integer;
    FFileName: string;
    FText: string;
    FChangedAt: UInt64;
    FAskedFile: string;
    FAskedText: string;
    FAskedAt: UInt64;
    FShown: TShown;
    /// <summary>Gezeigte Marken und die letzte Anfrage vergessen; laufende Antworten verfallen.</summary>
    procedure Forget;
    /// <summary>Server im Hintergrund nach den Zweigzielen des gemerkten Texts fragen.</summary>
    procedure Ask;
    /// <summary>Antwort AJson der Anfrage AGeneration für AFileName übernehmen; veraltete Antworten
    /// verfallen.</summary>
    procedure Answered(AGeneration: Integer; const AFileName, AJson: string);
    /// <summary>Lücken aus den Zielen und dem Bericht neu bestimmen.</summary>
    procedure Rebuild;
    /// <summary>Gelten die gezeigten Marken für AFileName?</summary>
    function ShownFor(const AFileName: string): Boolean;
    /// <summary>Datei und Text für die Ruhezeit merken und bei Bedarf fragen; AFileName steht im Bericht.</summary>
    procedure Settle(const AFileName, AText: string);
    /// <summary>Ist die Ruhezeit vorbei, und wurde dieser Stand weder gefragt noch gerade erst versucht?</summary>
    function AskDue: Boolean;
  public
    /// <summary>Marken anlegen; AScopeOf liefert den Scope des Moduls für die Anfrage an den Server.</summary>
    constructor Create(const AScopeOf: TAtlasBranchScopeFunc);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Wanted: Boolean;
    /// <inheritdoc/>
    procedure Track(const AFileName, AText: string; AOpened: Boolean);
    /// <inheritdoc/>
    function HasMarks(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function MarkAt(const AFileName: string; ALine: Integer; out ATone: TAtlasTestMarkTone): Boolean;
    /// <inheritdoc/>
    function TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean;
    /// <inheritdoc/>
    function GlyphAt(const AFileName: string; ALine: Integer): TAtlasTestBranchGlyph;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Internals.BranchTexts,
  Atlas.IDE.Tests.Testing.Internals.CoverageMarks,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts;

/// <summary>Zeilen des Berichts für AFileName; eigene Routine, damit die Referenz nur den Namen einfängt.</summary>
function HitsOf(const AFileName: string): TAtlasBranchHits;
var
  mFileName: string;
begin
  mFileName := AFileName;
  Result :=
    function(ALine: Integer): Integer
    begin
      Result := TAtlasTestsCoverageMarks.HitsAt(mFileName, ALine);
    end;
end;

/// <summary>Ist AFileName eine Delphi-Quelle, deren Zweige der Server liest (.pas, .dpr)?</summary>
function IsSource(const AFileName: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.pas') or SameText(ExtractFileExt(AFileName), '.dpr');
end;

{ TAtlasTestsBranchMarks }

constructor TAtlasTestsBranchMarks.Create(const AScopeOf: TAtlasBranchScopeFunc);
begin
  inherited Create;
  FScopeOf := AScopeOf;
end;

destructor TAtlasTestsBranchMarks.Destroy;
begin
  // Eine Antwort, die nach dem Ende noch einträfe, zählt nicht mehr.
  Inc(FGeneration);
  FScopeOf := nil;
  FShown := Default(TShown);
  inherited Destroy;
end;

function TAtlasTestsBranchMarks.Wanted: Boolean;
begin
  Result := TAtlasSettings.Current.TestCoverage and TAtlasTestingSettings.Current.TestCoverageBranches and
    TAtlasTestsCoverageMarks.Loaded;
end;

procedure TAtlasTestsBranchMarks.Forget;
begin
  Inc(FGeneration);
  FShown := Default(TShown);
  FAskedFile := '';
  FAskedText := '';
end;

function TAtlasTestsBranchMarks.ShownFor(const AFileName: string): Boolean;
begin
  Result := (FShown.FileName <> '') and TPathKeys.Same(FShown.FileName, AFileName);
end;

procedure TAtlasTestsBranchMarks.Rebuild;
begin
  FShown.Gaps := TAtlasBranches.Evaluate(FShown.Points, HitsOf(FShown.FileName));
  FShown.Version := TAtlasTestsCoverageMarks.ReportVersion;
end;

procedure TAtlasTestsBranchMarks.Track(const AFileName, AText: string; AOpened: Boolean);
begin
  if not Wanted then
  begin
    if (FShown.FileName <> '') or (FAskedFile <> '') then
    begin
      Forget;
    end;
    Exit;
  end;
  // Ohne die Datei im Bericht gibt es nichts abzuleiten.
  if IsSource(AFileName) and TAtlasTestsCoverageMarks.HasFile(AFileName) then
  begin
    Settle(AFileName, AText);
  end;
end;

procedure TAtlasTestsBranchMarks.Settle(const AFileName, AText: string);
begin
  // Neuer Bericht: die Lücken der gezeigten Datei neu bestimmen.
  if ShownFor(AFileName) and (FShown.Version <> TAtlasTestsCoverageMarks.ReportVersion) then
  begin
    Rebuild;
    TAtlasTestsHost.InvalidateGutter;
  end;
  if not TPathKeys.Same(FFileName, AFileName) or (FText <> AText) then
  begin
    FFileName := AFileName;
    FText := AText;
    FChangedAt := TAtlasTicks.Now;
  end
  else if AskDue then
  begin
    Ask;
  end;
end;

function TAtlasTestsBranchMarks.AskDue: Boolean;
begin
  // Erst nach der Ruhezeit; nicht, wenn dieser Stand schon gefragt (mit diesem Text) oder gerade erst versucht wurde.
  Result := (TAtlasTicks.Since(FChangedAt) >= cQuietMs) and
    not ((TPathKeys.Same(FAskedFile, FFileName) and (FAskedText = FText)) or
    ((FAskedAt <> 0) and (TAtlasTicks.Since(FAskedAt) < cRetryMs)));
end;

procedure TAtlasTestsBranchMarks.Ask;
var
  mGeneration: Integer;
  mFileName: string;
  mSelf: TAtlasTestsBranchMarks;
  mScope: IAtlasModuleScope;
begin
  FAskedAt := TAtlasTicks.Now;
  if not Assigned(FScopeOf) then
  begin
    Exit;
  end;
  mScope := FScopeOf();
  if mScope = nil then
  begin
    Exit;
  end;
  Inc(FGeneration);
  mGeneration := FGeneration;
  mFileName := FFileName;
  mSelf := Self;
  if TAtlasTestsHost.RunServerCommandAsync(mScope, TAtlasFeature.Build, TAtlasBranches.cCommand,
    TAtlasBranches.Arguments(TLspSessionJson.PathToUri(mFileName)), cTimeoutMs,
    procedure(AJson: string)
    begin
      mSelf.Answered(mGeneration, mFileName, AJson);
    end) then
  begin
    FAskedFile := FFileName;
    FAskedText := FText;
  end;
end;

procedure TAtlasTestsBranchMarks.Answered(AGeneration: Integer; const AFileName, AJson: string);
var
  mPoints: TArray<TAtlasBranchPoint>;
begin
  if AGeneration <> FGeneration then
  begin
    Exit;
  end;
  // Keine brauchbare Antwort (Zeitgrenze, Fehler): lieber keine Marke als eine falsche; der nächste Text fragt neu.
  if (AJson = '') or not TAtlasBranches.Parse(AJson, mPoints) then
  begin
    FShown := Default(TShown);
    FAskedFile := '';
    TAtlasTestsHost.InvalidateGutter;
    Exit;
  end;
  FShown.FileName := AFileName;
  FShown.Points := mPoints;
  Rebuild;
  TAtlasTestsHost.InvalidateGutter;
end;

function TAtlasTestsBranchMarks.HasMarks(const AFileName: string): Boolean;
begin
  Result := ShownFor(AFileName) and (Length(FShown.Gaps) > 0);
end;

function TAtlasTestsBranchMarks.MarkAt(const AFileName: string; ALine: Integer;
  out ATone: TAtlasTestMarkTone): Boolean;
begin
  // Rot wie die Zeile, die nie lief.
  ATone := TAtlasTestMarkTone.Bad;
  Result := ShownFor(AFileName) and (TAtlasBranches.FirstAt(FShown.Gaps, ALine) >= 0);
end;

function TAtlasTestsBranchMarks.GlyphAt(const AFileName: string; ALine: Integer): TAtlasTestBranchGlyph;
var
  mIndex: Integer;
begin
  Result := TAtlasTestBranchGlyph.Half;
  mIndex := -1;
  if ShownFor(AFileName) then
  begin
    mIndex := TAtlasBranches.FirstAt(FShown.Gaps, ALine);
  end;
  if mIndex >= 0 then
  begin
    Result := FShown.Gaps[mIndex].Glyph;
  end;
end;

function TAtlasTestsBranchMarks.TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean;
var
  mIndex: Integer;
  mLines: TArray<string>;
begin
  ATitle := '';
  AText := '';
  mIndex := -1;
  if ShownFor(AFileName) then
  begin
    mIndex := TAtlasBranches.FirstAt(FShown.Gaps, ALine);
  end;
  Result := mIndex >= 0;
  if not Result then
  begin
    Exit;
  end;
  ATitle := TAtlasBranchStrings.Title(FShown.Gaps[mIndex].Glyph);
  // Alle Seiten dieser Zeile, je eine Zeile des Tooltips.
  mLines := nil;
  while (mIndex <= High(FShown.Gaps)) and (FShown.Gaps[mIndex].Line = ALine) do
  begin
    mLines := mLines + [TAtlasBranchStrings.SideText(FShown.Gaps[mIndex])];
    Inc(mIndex);
  end;
  mLines := mLines + [TAtlasBranchStrings.Text(TAtlasBranchTextId.TipDerived)];
  if TAtlasTestsCoverageMarks.SourceNewer(AFileName) then
  begin
    mLines := mLines + [TAtlasTestsStrings.Text(TAtlasTestsTextId.CoverageTipOutdated)];
  end;
  mLines := mLines + [TAtlasTestsStrings.Fmt(TAtlasTestsTextId.CoverageTipReport,
    [TAtlasTestsCoverageMarks.ReportPath])];
  AText := string.Join(#10, mLines);
end;

end.
