/// <summary>Ablauf des Fensters „Atlas-Vergleich“ (#2055): Stände lesen, vom Server vergleichen lassen, zeigen; ohne
/// Open Tools API.</summary>
/// <remarks>
/// - Compare liest die Stände im Hintergrund, danach fragt es den Server nach dem Vergleich. Jeder Aufruf zählt
///   RunCount weiter; Ergebnisse von davor verfallen.
/// - Beim Branch stehen zuerst die Namen der geänderten Units da. Ihre Texte liest und vergleicht der Ablauf eine nach
///   der anderen und zeigt den Stand höchstens jede Sekunde, weil jedes Mal der Baum neu entsteht.
/// - Derselbe Vergleich noch einmal (F5): Der alte bleibt stehen, bis der neue fertig ist.
/// - Ohne Server gilt der Zeilenvergleich.
/// Was die Zeilen bedeuten, entscheidet IAtlasUnitComparePlan. Nach Close erreicht nichts mehr das Fenster. Nur im
/// Hauptthread; Protokoll ohne Namen.</remarks>
unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Session;

interface

uses
  System.SysUtils,
  Vcl.Forms,
  System.Diagnostics,
  Atlas.ToolsApi.Windows.Contract.DockSession,
  Atlas.ToolsApi.Windows.DockSession,
  Atlas.IDE.VersionControl.UnitCompare.Contract,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Cells,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Frame;

type
  /// <summary>Fragt den Server mit den Argumenten AArguments; ADone bekommt die Antwort, '' ohne. False: kein Server.
  /// </summary>
  TAtlasUnitCompareAsk = reference to function(const AArguments: string; const ADone: TProc<string>): Boolean;

  /// <summary>Was der Ablauf von außen bekommt (aus der Shell).</summary>
  TAtlasUnitCompareServices = record
    /// <summary>Frame des Fensters; nil ohne. Die IDE gibt ihn mit dem Fenster frei, deshalb jedes Mal
    /// gefragt.</summary>
    Frame: TFunc<TAtlasUnitCompareFrame>;
    /// <summary>Rechnung zum Vergleich.</summary>
    Plan: IAtlasUnitComparePlan;
    /// <summary>Stände aus der Versionsverwaltung. Nur im Hintergrund.</summary>
    Stands: IAtlasUnitCompareStands;
    /// <summary>Anfrage an den Server.</summary>
    Ask: TAtlasUnitCompareAsk;
    /// <summary>Arbeit im Hintergrund.</summary>
    Run: TAtlasDockRun;
    /// <summary>Unit im Editor; '' ohne oder bei einer anderen Datei.</summary>
    ActiveUnit: TFunc<string>;
    /// <summary>Projektdatei des aktiven Projekts in einer Arbeitskopie; '' ohne.</summary>
    ActiveProject: TFunc<string>;
    /// <summary>Hauptbranch zu einer Projektdatei; '' = main bzw. master.</summary>
    MainBranch: TFunc<string, string>;
    /// <summary>Text einer Datei im Editor; '', wenn sie dort nicht offen ist.</summary>
    EditorText: TFunc<string, string>;
    /// <summary>Datei an einer Zeile (0-basiert) im Editor zeigen.</summary>
    OpenFile: TProc<string, Integer>;
  end;

  /// <summary>Zugang zum laufenden Ablauf.</summary>
  IAtlasUnitCompareSession = interface(IAtlasDockSession)
    ['{A2E8D7C1-5B34-4F60-9C1E-83D06B7F45A9}']
    /// <summary>Verbindet den neuen Frame AFrame mit dem Ablauf und zeigt den Stand.</summary>
    procedure Wire(AFrame: TCustomFrame);
    /// <summary>Vergleicht die Stände zu AQuery.</summary>
    procedure Compare(const AQuery: TAtlasCompareQuery);
    /// <summary>Unit im Editor gegen den letzten Commit.</summary>
    procedure CompareActive;
    /// <summary>„Verschobene ausblenden“ nach der Einstellung; ändert nur etwas, wenn sie sich geändert hat.</summary>
    procedure SetHideMoved(AValue: Boolean);
  end;

  /// <summary>Ablauf des Fensters; lebt, bis das letzte Ergebnis aus dem Hintergrund da ist.</summary>
  TAtlasUnitCompareSession = class(TAtlasDockSession, IAtlasDockSession, IAtlasUnitCompareSession)
  private
    FServices: TAtlasUnitCompareServices;
    /// <summary>Einstellung „Verschobene ausblenden“, wie zuletzt übernommen.</summary>
    FHideMoved: Boolean;
    /// <summary>Stände in Arbeit; gezeigt wird FView.Reading.</summary>
    FReading: TAtlasCompareReading;
    /// <summary>Zeit seit dem letzten Zeigen eines Branch-Vergleichs.</summary>
    FShown: TStopwatch;
    /// <summary>Gezeigter Stand.</summary>
    FView: TAtlasUnitCompareView;
    { IAtlasUnitCompareSession }
    /// <inheritdoc/>
    procedure Compare(const AQuery: TAtlasCompareQuery);
    /// <inheritdoc/>
    procedure CompareActive;
    /// <inheritdoc/>
    procedure EnsureData;
    /// <inheritdoc/>
    procedure SetHideMoved(AValue: Boolean);
    /// <summary>Frame des Fensters; nil ohne oder nach Close.</summary>
    function Frame: TAtlasUnitCompareFrame;
    /// <summary>Rückrufe des Fensters.</summary>
    function Handlers: TAtlasUnitCompareHandlers;
    /// <summary>Stand zeigen.</summary>
    procedure Show;
    /// <summary>Zeilen und Zählung zu FView neu bestimmen und zeigen.</summary>
    procedure ShowRows;
    /// <summary>Unit AFileName gegen den letzten Commit; '' ohne Unit.</summary>
    procedure CompareFile(const AFileName: string);
    /// <summary>Alle Units des Branchs gegen seinen Abzweigpunkt.</summary>
    procedure CompareBranch;
    /// <summary>Stand AIndex aus der Auswahl „Stand“ vergleichen.</summary>
    procedure ChooseBase(AIndex: Integer);
    /// <summary>Denselben Vergleich mit den heutigen Ständen; beim letzten Commit für die Unit im Editor.</summary>
    procedure Refresh;
    /// <summary>AWork im Hintergrund, ADone danach, wenn der Lauf noch gilt.</summary>
    function Work(const AWork, ADone: TProc): Boolean;
    /// <summary>Gelesene Stände AReading übernehmen.</summary>
    procedure Loaded(const AReading: TAtlasCompareReading);
    /// <summary>Unit AIndex vergleichen; hinter der letzten ist der Vergleich fertig.</summary>
    procedure Next(AIndex: Integer);
    /// <summary>Texte der Unit AIndex beim Branch lesen.</summary>
    procedure ReadTexts(AIndex: Integer);
    /// <summary>Server nach dem Vergleich der Unit AIndex fragen.</summary>
    procedure Measure(AIndex: Integer);
    /// <summary>AUnit als Ergebnis zu AIndex übernehmen und mit der nächsten weitermachen.</summary>
    procedure Measured(AIndex: Integer; const AUnit: TAtlasCompareUnit);
    /// <summary>FReading zeigen.</summary>
    procedure Publish;
  protected
    /// <inheritdoc/>
    function CurrentFrame: TCustomFrame; override;
    /// <inheritdoc/>
    procedure Attach(AFrame: TCustomFrame); override;
    /// <inheritdoc/>
    procedure Detach(AFrame: TCustomFrame); override;
  public
    /// <summary>Ablauf mit den Diensten AServices, noch ohne Fenster; AHideMoved: Einstellung „Verschobene
    /// ausblenden“.</summary>
    constructor Create(const AServices: TAtlasUnitCompareServices; AHideMoved: Boolean);
  end;

implementation

uses
  Atlas.Text.Names,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard;

const
  /// <summary>Abstand, in dem ein Branch-Vergleich seinen Zwischenstand zeigt.</summary>
  cShowMs = 1000;

{ TAtlasUnitCompareSession }

constructor TAtlasUnitCompareSession.Create(const AServices: TAtlasUnitCompareServices; AHideMoved: Boolean);
begin
  inherited Create;
  FServices := AServices;
  FHideMoved := AHideMoved;
  FView.Filter.OnlyChanges := True;
  FView.Filter.HideMoved := AHideMoved;
end;

function TAtlasUnitCompareSession.CurrentFrame: TCustomFrame;
begin
  Result := FServices.Frame();
end;

procedure TAtlasUnitCompareSession.Attach(AFrame: TCustomFrame);
begin
  TAtlasUnitCompareFrame(AFrame).Bind(Handlers);
  Show;
end;

procedure TAtlasUnitCompareSession.Detach(AFrame: TCustomFrame);
begin
  if AFrame <> nil then
  begin
    TAtlasUnitCompareFrame(AFrame).Unbind;
  end;
  FServices := Default(TAtlasUnitCompareServices);
end;

function TAtlasUnitCompareSession.Frame: TAtlasUnitCompareFrame;
begin
  Result := TAtlasUnitCompareFrame(LiveFrame);
end;

function TAtlasUnitCompareSession.Handlers: TAtlasUnitCompareHandlers;
begin
  Result := Default(TAtlasUnitCompareHandlers);
  Result.Base :=
    procedure(AIndex: Integer)
    begin
      ChooseBase(AIndex);
    end;
  Result.Filter :=
    procedure(AFilter: TAtlasCompareFilter)
    begin
      FView.Filter := AFilter;
      ShowRows;
    end;
  Result.Refresh :=
    procedure
    begin
      Refresh;
    end;
  Result.Open :=
    procedure(AUnit, ALine: Integer)
    begin
      FServices.OpenFile(FView.Reading.Units[AUnit].FileName, ALine);
    end;
  Result.Place :=
    function(ARow: TAtlasCompareRow): Integer
    begin
      Result := FServices.Plan.PlaceOf(FView.Reading.Units[ARow.UnitIndex], ARow);
    end;
  Result.Lines :=
    function(ARow: TAtlasCompareRow): TArray<TAtlasCompareLine>
    begin
      Result := FServices.Plan.Lines(FView.Reading.Units[ARow.UnitIndex], ARow.Shown);
    end;
end;

procedure TAtlasUnitCompareSession.Show;
var
  mFrame: TAtlasUnitCompareFrame;
begin
  mFrame := Frame;
  if mFrame <> nil then
  begin
    mFrame.ShowView(FView);
  end;
end;

procedure TAtlasUnitCompareSession.ShowRows;
begin
  FView.Rows := FServices.Plan.Rows(FView.Reading.Units, FView.Tree, FView.Filter);
  FView.Totals := FServices.Plan.Totals(FView.Reading.Units);
  Show;
end;

procedure TAtlasUnitCompareSession.SetHideMoved(AValue: Boolean);
begin
  if AValue <> FHideMoved then
  begin
    FHideMoved := AValue;
    FView.Filter.HideMoved := AValue;
    ShowRows;
  end;
end;

procedure TAtlasUnitCompareSession.EnsureData;
begin
  if RunCount = 0 then
  begin
    CompareActive;
  end;
end;

procedure TAtlasUnitCompareSession.CompareActive;
begin
  CompareFile(FServices.ActiveUnit());
end;

procedure TAtlasUnitCompareSession.CompareFile(const AFileName: string);
var
  mQuery: TAtlasCompareQuery;
begin
  mQuery := Default(TAtlasCompareQuery);
  mQuery.Source := TAtlasCompareSource.LastCommit;
  mQuery.FileName := AFileName;
  if AFileName <> '' then
  begin
    mQuery.NewText := FServices.EditorText(AFileName);
  end;
  Compare(mQuery);
end;

procedure TAtlasUnitCompareSession.CompareBranch;
var
  mQuery: TAtlasCompareQuery;
begin
  mQuery := Default(TAtlasCompareQuery);
  mQuery.Source := TAtlasCompareSource.BranchPoint;
  mQuery.FileName := FServices.ActiveProject();
  if mQuery.FileName = '' then
  begin
    mQuery.FileName := FServices.ActiveUnit();
  end;
  if mQuery.FileName <> '' then
  begin
    mQuery.MainBranch := FServices.MainBranch(mQuery.FileName);
  end;
  Compare(mQuery);
end;

procedure TAtlasUnitCompareSession.ChooseBase(AIndex: Integer);
var
  mFile: string;
begin
  if AIndex = Ord(TAtlasCompareSource.BranchPoint) then
  begin
    CompareBranch;
  end
  else if AIndex = Ord(TAtlasCompareSource.LastCommit) then
  begin
    mFile := FView.Query.FileName;
    if (FView.Query.Source = TAtlasCompareSource.BranchPoint) or (mFile = '') then
    begin
      mFile := FServices.ActiveUnit();
    end;
    CompareFile(mFile);
  end;
end;

procedure TAtlasUnitCompareSession.Refresh;
var
  mFile: string;
begin
  case FView.Query.Source of
    TAtlasCompareSource.LastCommit:
      begin
        mFile := FServices.ActiveUnit();
        if mFile = '' then
        begin
          mFile := FView.Query.FileName;
        end;
        CompareFile(mFile);
      end;
    TAtlasCompareSource.BranchPoint:
      CompareBranch;
  else
    Compare(FView.Query);
  end;
end;

function TAtlasUnitCompareSession.Work(const AWork, ADone: TProc): Boolean;
var
  mKeep: IInterface;
  mDone: TProc;
  mRun: Integer;
begin
  mKeep := Self;
  mDone := ADone;
  mRun := RunCount;
  Result := FServices.Run(AWork,
    procedure
    begin
      if (mKeep <> nil) and Current(mRun) then
      begin
        TAtlasGuard.Run(TAtlasFeature.UnitCompare, mDone);
      end;
    end);
end;

procedure TAtlasUnitCompareSession.Compare(const AQuery: TAtlasCompareQuery);
var
  mStands: IAtlasUnitCompareStands;
  mQuery: TAtlasCompareQuery;
  mReading: TAtlasCompareReading;
  mStamp: string;
begin
  NextRun;
  mStamp := FView.Stamp;
  mQuery := AQuery;
  if mQuery.Source = TAtlasCompareSource.Texts then
  begin
    mQuery.FileName := TAtlasUnitCompareCells.FileNameOf(mQuery.FileName, mQuery.OldFileName);
  end;
  FView.Query := mQuery;
  FView.Refreshing := (FView.Phase = TAtlasComparePhase.Shown) and (FView.Stamp = mStamp) and
    (FView.Reading.Outcome = TAtlasVcsOutcome.Ok);
  if mQuery.FileName = '' then
  begin
    FView.Refreshing := False;
    FView.Phase := TAtlasComparePhase.NoUnit;
    Show;
    Exit;
  end;
  if not FView.Refreshing then
  begin
    FView.Phase := TAtlasComparePhase.Loading;
    FView.Reading.Units := nil;
    FView.Rows := nil;
  end;
  Show;
  // Nur eigene Kopien einfangen: Der Hintergrund liest keine Felder.
  mStands := FServices.Stands;
  mReading := Default(TAtlasCompareReading);
  mReading.Outcome := TAtlasVcsOutcome.Failed;
  if not Work(
    procedure
    begin
      mReading := mStands.Read(mQuery);
    end,
    procedure
    begin
      Loaded(mReading);
    end) then
  begin
    Loaded(mReading);
  end;
end;

procedure TAtlasUnitCompareSession.Loaded(const AReading: TAtlasCompareReading);
begin
  TAtlasGuard.Log(Format('Unit compare: %s, %d units', [AtlasVcsOutcomeName(AReading.Outcome),
    Length(AReading.Units)]));
  FReading := AReading;
  FShown := TStopwatch.StartNew;
  if not FView.Refreshing and (FReading.Units <> nil) then
  begin
    // Die Namen der Units bzw. „wird verglichen“ stehen sofort da.
    Publish;
  end;
  Next(0);
end;

procedure TAtlasUnitCompareSession.Publish;
begin
  FView.Phase := TAtlasComparePhase.Shown;
  FView.Reading := FReading;
  // Eigene Liste: FReading füllt sich weiter, während diese gezeigt wird.
  FView.Reading.Units := Copy(FReading.Units);
  ShowRows;
end;

procedure TAtlasUnitCompareSession.Next(AIndex: Integer);
begin
  if AIndex > High(FReading.Units) then
  begin
    FView.Refreshing := False;
    Publish;
  end
  else if FReading.Units[AIndex].Progress <> TAtlasCompareProgress.Waiting then
  begin
    Next(AIndex + 1);
  end
  else if FView.Query.Source = TAtlasCompareSource.BranchPoint then
  begin
    ReadTexts(AIndex);
  end
  else
  begin
    Measure(AIndex);
  end;
end;

procedure TAtlasUnitCompareSession.ReadTexts(AIndex: Integer);
var
  mStands: IAtlasUnitCompareStands;
  mReading: TAtlasCompareReading;
  mAsked, mUnit: TAtlasCompareUnit;
  mText: string;
begin
  mStands := FServices.Stands;
  mAsked := FReading.Units[AIndex];
  // Scheitert das Lesen mit einer Ausnahme, bleibt es dabei.
  mUnit := mAsked;
  mUnit.Progress := TAtlasCompareProgress.Unreadable;
  mReading := FReading;
  mReading.Units := nil;
  mText := FServices.EditorText(mUnit.FileName);
  if not Work(
    procedure
    begin
      mUnit := mStands.ReadUnit(mReading, mAsked, mText);
    end,
    procedure
    begin
      FReading.Units[AIndex] := mUnit;
      if mUnit.Progress = TAtlasCompareProgress.Waiting then
      begin
        Measure(AIndex);
      end
      else
      begin
        Measured(AIndex, mUnit);
      end;
    end) then
  begin
    Measured(AIndex, mUnit);
  end;
end;

procedure TAtlasUnitCompareSession.Measure(AIndex: Integer);
var
  mKeep: IInterface;
  mUnit: TAtlasCompareUnit;
  mRun: Integer;
begin
  mKeep := Self;
  mRun := RunCount;
  mUnit := FReading.Units[AIndex];
  if mUnit.Kind <> TAtlasCompareUnitKind.Both then
  begin
    // Eine neue oder entfernte Unit hat nichts, womit der Server sie vergleichen könnte.
    Measured(AIndex, FServices.Plan.ByLines(mUnit, TAtlasCompareReason.None));
    Exit;
  end;
  if (FView.Query.Source = TAtlasCompareSource.Texts) and not TTextNames.IsPascalFile(mUnit.FileName) then
  begin
    // Der Verlauf der IDE zeigt auch Formulare und Projektdateien.
    Measured(AIndex, FServices.Plan.ByLines(mUnit, TAtlasCompareReason.NotPascal));
    Exit;
  end;
  if not FServices.Ask(FServices.Plan.Arguments(mUnit),
    procedure(AAnswer: string)
    begin
      if (mKeep <> nil) and Current(mRun) then
      begin
        TAtlasGuard.Run(TAtlasFeature.UnitCompare,
          procedure
          begin
            Measured(AIndex, FServices.Plan.Read(mUnit, AAnswer));
          end);
      end;
    end) then
  begin
    Measured(AIndex, FServices.Plan.ByLines(mUnit, TAtlasCompareReason.NoServer));
  end;
end;

procedure TAtlasUnitCompareSession.Measured(AIndex: Integer; const AUnit: TAtlasCompareUnit);
begin
  FReading.Units[AIndex] := AUnit;
  if not FView.Refreshing and (AIndex < High(FReading.Units)) and
    ((AIndex = 0) or (FShown.ElapsedMilliseconds >= cShowMs)) then
  begin
    Publish;
    FShown := TStopwatch.StartNew;
  end;
  Next(AIndex + 1);
end;

end.
