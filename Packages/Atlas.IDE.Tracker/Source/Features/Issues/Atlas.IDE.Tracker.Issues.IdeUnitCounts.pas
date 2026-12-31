/// <summary>Dienst des Hinweises „N offene Issues erwähnen diese Unit“: fragt den Tracker zur sichtbaren Unit und
/// beantwortet den Zeichner aus der Ablage.</summary>
/// <remarks>
/// issues.counts.editor (#2440). Ein Takt (cTickMs) sieht nach, welche Unit vorn
/// ist; wann gefragt wird, entscheidet Atlas.IDE.Tracker.Issues.Internals.UnitCounts
/// (Ruhezeit, Fristen, Fehlerpause). Es läuft höchstens eine Abfrage zugleich,
/// nur für die Unit im vordersten Editor und nur, solange die IDE vorn ist. Zeigt
/// die Leiste aus issues.mentions (#2139) etwas zur Datei oder ist der Hinweis
/// dort ausgeblendet (Hook Covered), gibt es weder Hinweis noch Abfrage.
/// Abgeschaltet und Stop verwerfen die laufende Abfrage (FGeneration). Schaltet der
/// Wächter die Funktion ab, kommt ihre Antwort nie an; deshalb zählt sie dann
/// nicht mehr als laufend (FRunning). Die Abfrage
/// aus „Meine Issues“ gilt hier nicht: Gezählt wird im ganzen Projekt. Protokoll
/// nur bei Fehlern und anonym: Anbieter und Fehlerart. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.IdeUnitCounts;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Counts,
  Atlas.IDE.Tracker.Issues.Contract.UnitCounts,
  Atlas.IDE.Tracker.Issues.IdeMentions,
  Atlas.IDE.Tracker.Issues.Internals.UnitCounts;

type
  /// <summary>Was der Dienst von „Meine Issues“ und dem Editor braucht; die Shell setzt alles.</summary>
  TAtlasUnitCountHooks = record
    /// <summary>Datei im vordersten Editor; '' ohne oder wenn kein Quelltext vorn ist.</summary>
    FileInFront: TFunc<string>;
    /// <summary>Kein Hinweis für diese Datei: Die Leiste aus issues.mentions zeigt etwas, oder er ist dort
    /// ausgeblendet.</summary>
    Covered: TFunc<string, Boolean>;
    /// <summary>Tracker des aktiven Projekts.</summary>
    Target: TAtlasMentionTargetHook;
    /// <summary>Anbieter zum Namen.</summary>
    Provider: TFunc<string, IAtlasTrackerProvider>;
    /// <summary>Transport mit Token (im Hintergrund).</summary>
    Transport: TAtlasMentionTransportHook;
    /// <summary>Hintergrundarbeit.</summary>
    Run: TAtlasMentionRunHook;
    /// <summary>Der Hinweis im vordersten Editor hat sich geändert: neu zeichnen.</summary>
    Changed: TProc;
    /// <summary>Klick: Issues zeigen, die beim Tracker die Unit erwähnen.</summary>
    Open: TProc<TAtlasTrackerTarget, string>;
  end;

  /// <summary>Hält die Zahlen der gesehenen Units aktuell.</summary>
  TAtlasIdeUnitCounts = class(TInterfacedObject, IAtlasUnitCounts)
  public const
    /// <summary>Takt in Millisekunden.</summary>
    cTickMs = 500;
    /// <summary>Zeitgrenze einer Abfrage.</summary>
    cTimeoutMs = 15000;
  private type
    /// <summary>Antwort des Trackers.</summary>
    TAnswer = record
      /// <summary>Zahl und Kennungen; nur ohne Fehler.</summary>
      Count: TAtlasMentionCount;
      /// <summary>Fehlerart; None nach einer Antwort.</summary>
      Error: TAtlasCiFetchError;
    end;
  private
    /// <summary>Was Editor und „Meine Issues“ liefern.</summary>
    FHooks: TAtlasUnitCountHooks;
    /// <summary>Zwischen Start und Stop.</summary>
    FStarted: Boolean;
    /// <summary>Hält den Takt; nil ohne.</summary>
    FTicker: IInterface;
    /// <summary>Zahlen, Fristen und Ruhezeit.</summary>
    FCounts: TAtlasUnitCounts;
    /// <summary>Tracker des aktiven Projekts, ohne Abfrage; ohne Server keiner.</summary>
    FTarget: TAtlasTrackerTarget;
    /// <summary>Nummer der laufenden Abfrage; 0 ohne.</summary>
    FRunning: Integer;
    /// <summary>Expire kam während der laufenden Abfrage: Nach ihrer Antwort gilt keine Frist.</summary>
    FStale: Boolean;
    /// <summary>Nummer der letzten Abfrage.</summary>
    FAsked: Integer;
    /// <summary>Kennung der gültigen Abfrage; ältere Antworten verfallen.</summary>
    FGeneration: Integer;
    /// <summary>Datei, die beim letzten Takt vorn war.</summary>
    FSeenFile: string;
    /// <summary>Ihr Hinweis nach dem letzten Zeichnen; '' ohne.</summary>
    FSeenHint: string;
    /// <summary>Takt des Zeitgebers: Tick unter dem Wächter; ausgeschaltet gibt es keine laufende Abfrage.</summary>
    procedure Beat;
    /// <summary>Alles vergessen und die laufende Abfrage verwerfen.</summary>
    procedure Forget;
    /// <summary>Übernimmt den Tracker des aktiven Projekts.</summary>
    procedure Follow;
    /// <summary>Kein Hinweis für AFileName (Hook Covered)?</summary>
    function Covered(const AFileName: string): Boolean;
    /// <summary>Zahl zu AFileName aus der Ablage; False ohne Hinweis.</summary>
    function Find(const AFileName: string; out ACount: TAtlasMentionCount): Boolean;
    /// <summary>Lässt neu zeichnen, wenn sich der Hinweis der Datei AFileName geändert hat.</summary>
    procedure Publish(const AFileName: string);
    /// <summary>Fragt den Tracker im Hintergrund nach AUnit.</summary>
    procedure Ask(const AUnit: string);
    /// <summary>Übernimmt die Antwort AAnswer von ATarget zu AUnit.</summary>
    procedure Answered(const ATarget: TAtlasTrackerTarget; const AUnit: string; const AAnswer: TAnswer);
    /// <summary>ADone nur, solange die jetzige Abfrage gilt; beendet sie dabei (FRunning) und hält den Dienst.
    /// </summary>
    function WhileValid(const ADone: TProc): TProc;
    /// <summary>Im Hintergrund: Zahl und Kennungen zu AUnit.</summary>
    class function Count(const AProvider: IAtlasTrackerProvider; const ATransport: TAtlasMentionTransportHook;
      const ATarget: TAtlasTrackerTarget; const AUnit: string): TAnswer; static;
  public
    /// <summary>Dienst mit AHooks; Start beginnt den Takt.</summary>
    constructor Create(const AHooks: TAtlasUnitCountHooks);
    /// <summary>Gibt die Ablage frei.</summary>
    destructor Destroy; override;
    /// <summary>Beginnt den Takt.</summary>
    procedure Start;
    /// <summary>Hält den Takt an und löst die Hooks; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Ein Takt: sichtbare Unit bestimmen und den Tracker fragen, wenn es an der Zeit ist.</summary>
    procedure Tick;
    /// <summary>„Jetzt abfragen“: Der nächste Takt fragt neu; der Hinweis bleibt bis dahin.</summary>
    procedure Expire;
    /// <summary>issues.counts.editor an und Atlas eingeschaltet?</summary>
    class function Enabled: Boolean; static;
    { IAtlasUnitCounts }
    /// <inheritdoc/>
    function HintAt(const AFileName, ALine: string; out ACount: TAtlasMentionCount): Boolean;
    /// <inheritdoc/>
    procedure Open(const AFileName: string);
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Settings,
  Atlas.IDE.Tracker.Issues.Views,
  Atlas.IDE.Tracker.Issues.Internals.MentionBook,
  Atlas.IDE.Tracker.Issues.Internals.MentionHeads;

const
  /// <summary>Protokollzeile einer gescheiterten Abfrage: Anbieter, Fehlerart.</summary>
  cLogFailed = 'Offene Issues je Unit: %s, %s'; // german-ok Protokoll

{ TAtlasIdeUnitCounts }

constructor TAtlasIdeUnitCounts.Create(const AHooks: TAtlasUnitCountHooks);
begin
  inherited Create;
  FHooks := AHooks;
  FCounts := TAtlasUnitCounts.Create;
  FTarget := TAtlasTrackerTarget.Create('', '', '', '');
end;

destructor TAtlasIdeUnitCounts.Destroy;
begin
  FCounts.Free;
  inherited Destroy;
end;

procedure TAtlasIdeUnitCounts.Start;
var
  mOwner: TAtlasIdeUnitCounts;
begin
  FStarted := True;
  // Kein Halten von Self: Stop gibt den Takt frei, bevor der Dienst geht.
  mOwner := Self;
  FTicker := TAtlasTrackerViews.Host.StartTicker(cTickMs,
    procedure
    begin
      mOwner.Beat;
    end);
end;

procedure TAtlasIdeUnitCounts.Stop;
begin
  FStarted := False;
  FTicker := nil;
  Forget;
  FHooks := Default(TAtlasUnitCountHooks);
end;

procedure TAtlasIdeUnitCounts.Beat;
begin
  if TAtlasGuard.Disabled(TAtlasFeature.IssueCounts) then
  begin
    Forget;
    FRunning := 0;
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.IssueCounts, Tick);
end;

procedure TAtlasIdeUnitCounts.Forget;
begin
  Inc(FGeneration);
  FCounts.Clear;
  FTarget := TAtlasTrackerTarget.Create('', '', '', '');
end;

procedure TAtlasIdeUnitCounts.Follow;
begin
  if not FHooks.Target(FTarget) then
  begin
    FTarget := TAtlasTrackerTarget.Create('', '', '', '');
  end;
  FTarget.Query := '';
end;

procedure TAtlasIdeUnitCounts.Tick;
var
  mFile, mUnit: string;
begin
  if not FStarted then
  begin
    Exit;
  end;
  if not Enabled then
  begin
    Forget;
    Publish(FSeenFile);
    Exit;
  end;
  if not TAtlasTrackerViews.Host.AppActive then
  begin
    FCounts.Rest;
    Exit;
  end;
  Follow;
  mFile := FHooks.FileInFront();
  mUnit := TAtlasMentionBook.NameOf(mFile);
  Publish(mFile);
  if (mUnit = '') or (FTarget.Server = '') or Covered(mFile) then
  begin
    FCounts.Rest;
  end
  else if FCounts.Due(FTarget.Key, mUnit) and (FRunning = 0) then
  begin
    Ask(mUnit);
  end;
end;

procedure TAtlasIdeUnitCounts.Ask(const AUnit: string);
var
  mProvider: IAtlasTrackerProvider;
  mTransport: TAtlasMentionTransportHook;
  mTarget: TAtlasTrackerTarget;
  mUnit: string;
  mAnswer: TAnswer;
begin
  mProvider := FHooks.Provider(FTarget.Provider);
  mTransport := FHooks.Transport;
  mTarget := FTarget;
  mUnit := AUnit;
  // Gilt, wenn die Arbeit mit einer Ausnahme endet.
  mAnswer.Count := TAtlasMentionCount.Create(cAtlasCountUnknown, nil);
  mAnswer.Error := TAtlasCiFetchError.Network;
  Inc(FAsked);
  FRunning := FAsked;
  FStale := False;
  FCounts.Asked;
  if not FHooks.Run(
    procedure
    begin
      mAnswer := Count(mProvider, mTransport, mTarget, mUnit);
    end,
    WhileValid(
      procedure
      begin
        Answered(mTarget, mUnit, mAnswer);
      end)) then
  begin
    FRunning := 0;
  end;
end;

class function TAtlasIdeUnitCounts.Count(const AProvider: IAtlasTrackerProvider;
  const ATransport: TAtlasMentionTransportHook; const ATarget: TAtlasTrackerTarget; const AUnit: string): TAnswer;
var
  mCounts: IAtlasTrackerIssueCounts;
begin
  Result.Count := TAtlasMentionCount.Create(cAtlasCountUnknown, nil);
  Result.Error := TAtlasCiFetchError.NotConfigured;
  if Supports(AProvider, IAtlasTrackerIssueCounts, mCounts) and
    mCounts.CountMentions(TAtlasTrackerCall.Create(ATarget, ATransport(AProvider, ATarget), cTimeoutMs), AUnit,
    cAtlasUnitCountKeys, Result.Count, Result.Error) then
  begin
    Result.Error := TAtlasCiFetchError.None;
  end;
end;

function TAtlasIdeUnitCounts.WhileValid(const ADone: TProc): TProc;
var
  mKeep: IInterface;
  mOwner: TAtlasIdeUnitCounts;
  mGeneration, mRunning: Integer;
  mDone: TProc;
begin
  // Eigene Routine: Läge die Methodenreferenz in Ask neben einer, die sie benutzt, hielten sich beide fest.
  mKeep := Self;
  mOwner := Self;
  mGeneration := FGeneration;
  mRunning := FRunning;
  mDone := ADone;
  Result :=
    procedure
    begin
      // Erst jetzt darf die nächste Abfrage beginnen, auch wenn diese Antwort verfällt.
      if mOwner.FRunning = mRunning then
      begin
        mOwner.FRunning := 0;
      end;
      if (mKeep <> nil) and (mOwner.FGeneration = mGeneration) then
      begin
        mDone();
      end;
    end;
end;

procedure TAtlasIdeUnitCounts.Answered(const ATarget: TAtlasTrackerTarget; const AUnit: string;
  const AAnswer: TAnswer);
begin
  if AAnswer.Error = TAtlasCiFetchError.None then
  begin
    FCounts.Take(ATarget.Key, AUnit, AAnswer.Count);
  end
  else
  begin
    FCounts.Failed(ATarget.Key);
    TAtlasGuard.Log(Format(cLogFailed, [ATarget.Provider, TAtlasCiBuild.ErrorKey(AAnswer.Error)],
      TFormatSettings.Invariant));
  end;
  if FStale then
  begin
    // Diese Antwort hat Frist oder Pause neu gesetzt; gefragt wurde aber vor „Jetzt abfragen“ bzw. dem neuen Token.
    Expire;
  end;
  Publish(FSeenFile);
end;

function TAtlasIdeUnitCounts.Covered(const AFileName: string): Boolean;
begin
  Result := Assigned(FHooks.Covered) and FHooks.Covered(AFileName);
end;

function TAtlasIdeUnitCounts.Find(const AFileName: string; out ACount: TAtlasMentionCount): Boolean;
begin
  ACount := TAtlasMentionCount.Create(cAtlasCountUnknown, nil);
  Result := FCounts.Find(FTarget.Key, TAtlasMentionBook.NameOf(AFileName), ACount) and not Covered(AFileName);
end;

procedure TAtlasIdeUnitCounts.Publish(const AFileName: string);
var
  mCount: TAtlasMentionCount;
  mHint: string;
  mChanged: Boolean;
begin
  mHint := '';
  if Find(AFileName, mCount) then
  begin
    mHint := IntToStr(mCount.Count) + ' ' + string.Join(',', mCount.Keys);
  end;
  // Eine andere Datei zeichnet der Editor beim Wechseln ohnehin; ihre Antwort kann aber danach gekommen sein.
  mChanged := (mHint <> FSeenHint) and (TPathKeys.Same(AFileName, FSeenFile) or (mHint <> ''));
  FSeenFile := AFileName;
  FSeenHint := mHint;
  if mChanged and Assigned(FHooks.Changed) then
  begin
    FHooks.Changed();
  end;
end;

procedure TAtlasIdeUnitCounts.Expire;
begin
  FCounts.Expire;
  FStale := FRunning <> 0;
end;

class function TAtlasIdeUnitCounts.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.Enabled and TAtlasTrackerIssuesSettings.Current.IssuesCountsEditor and
    not TAtlasGuard.Disabled(TAtlasFeature.IssueCounts);
end;

function TAtlasIdeUnitCounts.HintAt(const AFileName, ALine: string; out ACount: TAtlasMentionCount): Boolean;
begin
  ACount := TAtlasMentionCount.Create(cAtlasCountUnknown, nil);
  // Zuerst die Zeile: Der Editor fragt zu jeder, die er zeichnet.
  Result := TAtlasMentionHeads.IsUnitHead(ALine, TAtlasMentionBook.NameOf(AFileName)) and Enabled and
    Find(AFileName, ACount);
end;

procedure TAtlasIdeUnitCounts.Open(const AFileName: string);
var
  mUnit: string;
begin
  mUnit := TAtlasMentionBook.NameOf(AFileName);
  if FStarted and (FTarget.Server <> '') and (mUnit <> '') then
  begin
    FHooks.Open(FTarget, mUnit);
  end;
end;

end.
