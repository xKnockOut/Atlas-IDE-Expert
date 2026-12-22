/// <summary>Lücken im Index für den Status des Servers: wie viele fehlende Units Projekt-Units einbinden.</summary>
/// <remarks>
/// Host-Rolle Core: Lücken im Index für den Status des Servers (#2993): wie viele fehlende Units Projekt-Units
/// einbinden und welche davon am häufigsten. Die Auswertung liest die uses-Listen aller Projekt-Units und läuft deshalb
/// nur, wenn sich der Index seit der letzten Auswertung geändert hat (ISymbolIndex.Generation); der Status wird alle
/// paar Sekunden geholt. Report liefert für „Ganze Liste“ der Einrichtung den Bericht von get_index_coverage mit
/// allen Lücken.</remarks>
unit Core.IndexGapStatus;

interface

uses
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.ServerStatus;

type
  TCoreIndexGapStatus = class
  private
    FLock: TObject;
    FValid: Boolean;
    FGeneration: Int64;
    FNamespaces: string;
    FCount: Integer;
    FGaps: TArray<TServerIndexGap>;
    /// <summary>Gemerkte Auswertung in ACount und AGaps; False, wenn Generation AGeneration oder ANamespaces
    /// abweichen.</summary>
    function Cached(AGeneration: Int64; const ANamespaces: string; out ACount: Integer;
      out AGaps: TArray<TServerIndexGap>): Boolean;
    /// <summary>Merkt die Auswertung ACount und AGaps zu AGeneration und ANamespaces.</summary>
    procedure Store(AGeneration: Int64; const ANamespaces: string; ACount: Integer;
      const AGaps: TArray<TServerIndexGap>);
  public
    /// <summary>Leerer Zwischenspeicher.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Trägt die Lücken des Index in AStatus ein und setzt IndexGapsKnown; ohne Index (nil) bleibt der
    /// Status unverändert.</summary>
    procedure Fill(const AIndex: ISymbolIndex; const ANamespaces: TArray<string>; var AStatus: TServerStatus);
    /// <summary>Markdown-Bericht mit allen Lücken der Projekt-Units samt Gründen, Nutzern und betroffenen Regeln;
    /// darunter der Stand ALibraryNames des Namensindex der Bibliothek (#4020). '' ohne Index.</summary>
    function Report(const AIndex: ISymbolIndex; const ANamespaces: TArray<string>;
      const ALibraryNames: TLibraryNameStage): string;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Locked,
  Atlas.Common.Index.Gaps,
  Atlas.Common.Index.Coverage,
  Atlas.Common.Index.Coverage.Report;

{ TCoreIndexGapStatus }

constructor TCoreIndexGapStatus.Create;
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
end;

destructor TCoreIndexGapStatus.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

function TCoreIndexGapStatus.Cached(AGeneration: Int64; const ANamespaces: string; out ACount: Integer;
  out AGaps: TArray<TServerIndexGap>): Boolean;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FValid and (FGeneration = AGeneration) and (FNamespaces = ANamespaces);
    ACount := FCount;
    AGaps := FGaps;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TCoreIndexGapStatus.Store(AGeneration: Int64; const ANamespaces: string; ACount: Integer;
  const AGaps: TArray<TServerIndexGap>);
begin
  System.TMonitor.Enter(FLock);
  try
    FValid := True;
    FGeneration := AGeneration;
    FNamespaces := ANamespaces;
    FCount := ACount;
    FGaps := AGaps;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TCoreIndexGapStatus.Fill(const AIndex: ISymbolIndex; const ANamespaces: TArray<string>;
  var AStatus: TServerStatus);
var
  mOptions: TIndexCoverageOptions;
  mCoverage: TIndexCoverage;
  mItem: TIndexCoverageItem;
  mKey: string;
  mGeneration: Int64;
  mCount: Integer;
  mGaps: TArray<TServerIndexGap>;
begin
  if AIndex = nil then
  begin
    Exit;
  end;
  mKey := string.Join(';', ANamespaces);
  mGeneration := AIndex.Generation;
  if not Cached(mGeneration, mKey, mCount, mGaps) then
  begin
    mOptions := TIndexCoverageOptions.Default;
    mOptions.Namespaces := ANamespaces;
    mOptions.MaxExamples := 1;
    mCoverage := TIndexCoverageAnalysis.Analyze(AIndex, mOptions);
    mCount := mCoverage.Missing;
    mGaps := nil;
    for mItem in mCoverage.Items do
    begin
      if (mItem.Gap.Reason <> TIndexGapReason.InactiveBranch) and (Length(mGaps) < TServerStatus.cMaxIndexGaps) then
      begin
        mGaps := mGaps + [TServerIndexGap.Make(mItem.Gap.UnitName, TIndexCoverageReport.ReasonName(mItem.Gap.Reason),
          mItem.Users)];
      end;
    end;
    // Während eines Aufbaus ändert sich die Liste ohne neue Generation: dann nicht merken.
    if not mCoverage.Building then
    begin
      Store(mGeneration, mKey, mCount, mGaps);
    end;
  end;
  AStatus.IndexGapsKnown := True;
  AStatus.IndexGapCount := mCount;
  AStatus.IndexGaps := mGaps;
end;

function TCoreIndexGapStatus.Report(const AIndex: ISymbolIndex; const ANamespaces: TArray<string>;
  const ALibraryNames: TLibraryNameStage): string;
var
  mOptions: TIndexCoverageOptions;
begin
  if AIndex = nil then
  begin
    Exit('');
  end;
  mOptions := TIndexCoverageOptions.Default;
  mOptions.Namespaces := ANamespaces;
  mOptions.LibraryNames := ALibraryNames;
  Result := TIndexCoverageReport.Markdown(TIndexCoverageAnalysis.Analyze(AIndex, mOptions), -1);
end;

end.
