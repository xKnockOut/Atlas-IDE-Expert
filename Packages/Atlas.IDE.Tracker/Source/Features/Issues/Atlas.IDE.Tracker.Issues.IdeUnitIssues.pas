/// <summary>Klick auf „N offene Issues erwähnen diese Unit“: zeigt die Issues in „Meine Issues“, sonst im
/// Ergebnisfenster.</summary>
/// <remarks>
/// Zum Hinweis aus issues.counts.editor (#2440). Die Issues holt
/// IAtlasTrackerProvider.Search im Hintergrund, höchstens cMaxIssues, mit dem
/// Suchtext des Anbieters (IAtlasTrackerIssueCounts.MentionText), also dieselben,
/// die der Hinweis zählt. „Meine Issues“ nimmt sie nur als Filter an, wenn der
/// Bereich auf der Willkommensseite steht und denselben Tracker zeigt: Ein Filter
/// gilt für das gewählte Projekt, und „Alle“ bzw. „Alle zusammen“ kennt keinen.
/// Ohne Treffer und nach Fehlern steht der Grund als Titel im Ergebnisfenster. Es
/// zählt der letzte Klick; ältere Suchen verfallen. Vor der Freigabe hält die
/// Shell die Hintergrundarbeit an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.IdeUnitIssues;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.IdeMentions,
  Atlas.IDE.Tracker.Issues.IdeMentionList;

type
  /// <summary>Was „Meine Issues“ gerade zeigt.</summary>
  TAtlasUnitIssuesPlace = record
    /// <summary>Willkommensseite und Bereich „Meine Issues“ sind eingeschaltet.</summary>
    Shown: Boolean;
    /// <summary>„Alle“ bzw. „Alle zusammen“: Ein Filter gilt dort nicht.</summary>
    Combined: Boolean;
    /// <summary>Tracker des gewählten Projekts, auch mit Abfrage.</summary>
    Target: TAtlasTrackerTarget;
  end;

  /// <summary>„Meine Issues“ auf AIssues beschränken und zeigen; ACaption steht in der Filterzeile.</summary>
  TAtlasUnitIssuesFilter = reference to procedure(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>);

  /// <summary>Was der Klick von „Meine Issues“ und dem Ergebnisfenster braucht; die Shell setzt alles.</summary>
  TAtlasUnitIssuesHooks = record
    /// <summary>Anbieter zum Namen.</summary>
    Provider: TFunc<string, IAtlasTrackerProvider>;
    /// <summary>Transport mit Token (im Hintergrund).</summary>
    Transport: TAtlasMentionTransportHook;
    /// <summary>Hintergrundarbeit.</summary>
    Run: TAtlasMentionRunHook;
    /// <summary>Zustand von „Meine Issues“.</summary>
    Place: TFunc<TAtlasUnitIssuesPlace>;
    /// <summary>„Meine Issues“ mit Filter zeigen.</summary>
    ShowFilter: TAtlasUnitIssuesFilter;
    /// <summary>Ergebnisfenster.</summary>
    ShowList: TAtlasMentionShowList;
    /// <summary>Issue in der Vorschau bzw. im Browser zeigen.</summary>
    ShowIssue: TProc<TAtlasTrackerTarget, string>;
  end;

  /// <summary>Holt die Issues zu einer Unit und zeigt sie.</summary>
  TAtlasIdeUnitIssues = class
  public const
    /// <summary>Höchstens so viele Issues holt ein Klick.</summary>
    cMaxIssues = 50;
    /// <summary>Zeitgrenze der Suche.</summary>
    cTimeoutMs = 15000;
  private type
    /// <summary>Antwort des Trackers.</summary>
    TAnswer = record
      /// <summary>Gefundene Issues.</summary>
      Issues: TArray<TAtlasTrackerIssue>;
      /// <summary>Fehlerart; None nach einer Antwort.</summary>
      Error: TAtlasCiFetchError;
    end;
  private
    /// <summary>Was „Meine Issues“ und Ergebnisfenster liefern.</summary>
    FHooks: TAtlasUnitIssuesHooks;
    /// <summary>Laufende Suche, Tracker und Unit; '' ohne.</summary>
    FRunning: string;
    /// <summary>So lange gilt sie als laufend: Schaltet der Wächter die Funktion ab, kommt keine Antwort.</summary>
    FUntil: TAtlasDeadline;
    /// <summary>Nummer der letzten Suche; Antworten auf frühere verfallen.</summary>
    FSearch: Integer;
    /// <summary>Nummer der nächsten Liste im Ergebnisfenster; die Nummern fallen.</summary>
    FNextList: Integer;
    /// <summary>Tracker der Kennungen in FKeys.</summary>
    FTarget: TAtlasTrackerTarget;
    /// <summary>Kennung je Zeile der letzten Liste.</summary>
    FKeys: TArray<string>;
    /// <summary>Im Hintergrund: offene Issues, die AUnit erwähnen.</summary>
    class function Fetch(const AProvider: IAtlasTrackerProvider; const ATransport: TAtlasMentionTransportHook;
      const ATarget: TAtlasTrackerTarget; const AUnit: string): TAnswer; static;
    /// <summary>Nimmt „Meine Issues“ einen Filter für ATarget an?</summary>
    function Fits(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Zeigt AIssues in „Meine Issues“.</summary>
    procedure ShowFilter(const AUnit: string; const AIssues: TArray<TAtlasTrackerIssue>);
    /// <summary>Titel der Liste zu AAnswer.</summary>
    class function TitleOf(const AUnit: string; const AAnswer: TAnswer): string; static;
    /// <summary>Zeigt AAnswer im Ergebnisfenster.</summary>
    procedure ShowList(const ATarget: TAtlasTrackerTarget; const AUnit: string; const AAnswer: TAnswer);
  public
    /// <summary>AHooks: alle gesetzt; AFirstList: Nummer der ersten Liste im Ergebnisfenster.</summary>
    constructor Create(const AHooks: TAtlasUnitIssuesHooks; AFirstList: Integer);
    /// <summary>Sucht bei ATarget die offenen Issues, die AUnit erwähnen, und zeigt sie.</summary>
    procedure Show(const ATarget: TAtlasTrackerTarget; const AUnit: string);
    /// <summary>Klick auf das Issue AId der Liste AList: in der Vorschau zeigen.</summary>
    procedure IssueOpen(AList, AId: Integer);
  end;

implementation

uses
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Tracker.Issues.Contract.Counts,
  Atlas.IDE.Tracker.Issues.Texts,
  Atlas.IDE.Tracker.Issues.Internals.UnitIssueTexts;

{ TAtlasIdeUnitIssues }

constructor TAtlasIdeUnitIssues.Create(const AHooks: TAtlasUnitIssuesHooks; AFirstList: Integer);
begin
  inherited Create;
  FHooks := AHooks;
  FNextList := AFirstList;
  FTarget := TAtlasTrackerTarget.Create('', '', '', '');
end;

procedure TAtlasIdeUnitIssues.Show(const ATarget: TAtlasTrackerTarget; const AUnit: string);
var
  mProvider: IAtlasTrackerProvider;
  mTransport: TAtlasMentionTransportHook;
  mTarget: TAtlasTrackerTarget;
  mUnit, mRunning: string;
  mSearch: Integer;
  mAnswer: TAnswer;
begin
  mRunning := ATarget.Key + '|' + AUnit.ToLower;
  if (mRunning = FRunning) and not FUntil.Reached then
  begin
    Exit;
  end;
  FRunning := mRunning;
  FUntil := TAtlasDeadline.After(cTimeoutMs);
  Inc(FSearch);
  mSearch := FSearch;
  mProvider := FHooks.Provider(ATarget.Provider);
  mTransport := FHooks.Transport;
  mTarget := ATarget;
  mUnit := AUnit;
  // Gilt, wenn die Arbeit mit einer Ausnahme endet.
  mAnswer.Issues := nil;
  mAnswer.Error := TAtlasCiFetchError.Network;
  if not FHooks.Run(
    procedure
    begin
      mAnswer := Fetch(mProvider, mTransport, mTarget, mUnit);
    end,
    procedure
    begin
      if FSearch <> mSearch then
      begin
        Exit;
      end;
      FRunning := '';
      if (Length(mAnswer.Issues) > 0) and Fits(mTarget) then
      begin
        ShowFilter(mUnit, mAnswer.Issues);
      end
      else
      begin
        ShowList(mTarget, mUnit, mAnswer);
      end;
    end) then
  begin
    FRunning := '';
  end;
end;

class function TAtlasIdeUnitIssues.Fetch(const AProvider: IAtlasTrackerProvider;
  const ATransport: TAtlasMentionTransportHook; const ATarget: TAtlasTrackerTarget; const AUnit: string): TAnswer;
var
  mCounts: IAtlasTrackerIssueCounts;
begin
  Result.Issues := nil;
  Result.Error := TAtlasCiFetchError.NotConfigured;
  if not Supports(AProvider, IAtlasTrackerIssueCounts, mCounts) then
  begin
    Exit;
  end;
  if AProvider.Search(TAtlasTrackerCall.Create(ATarget, ATransport(AProvider, ATarget), cTimeoutMs),
    mCounts.MentionText(AUnit), cMaxIssues, Result.Issues, Result.Error) then
  begin
    Result.Error := TAtlasCiFetchError.None;
  end;
end;

function TAtlasIdeUnitIssues.Fits(const ATarget: TAtlasTrackerTarget): Boolean;
var
  mPlace: TAtlasUnitIssuesPlace;
  mWanted: TAtlasTrackerTarget;
begin
  mPlace := FHooks.Place();
  mPlace.Target.Query := '';
  mWanted := ATarget;
  mWanted.Query := '';
  Result := mPlace.Shown and not mPlace.Combined and SameText(mPlace.Target.Key, mWanted.Key);
end;

procedure TAtlasIdeUnitIssues.ShowFilter(const AUnit: string; const AIssues: TArray<TAtlasTrackerIssue>);
begin
  if Length(AIssues) < cMaxIssues then
  begin
    FHooks.ShowFilter(TAtlasUnitIssueTexts.Fmt(TAtlasUnitIssueTextId.Filter, [AUnit]), AIssues);
  end
  else
  begin
    FHooks.ShowFilter(TAtlasUnitIssueTexts.Fmt(TAtlasUnitIssueTextId.FilterFirst, [AUnit, cMaxIssues]), AIssues);
  end;
end;

class function TAtlasIdeUnitIssues.TitleOf(const AUnit: string; const AAnswer: TAnswer): string;
begin
  if AAnswer.Error <> TAtlasCiFetchError.None then
  begin
    Result := TAtlasUnitIssueTexts.Fmt(TAtlasUnitIssueTextId.ListFailed,
      [AUnit, TAtlasIssueMessages.FetchError(AAnswer.Error, AUnit)]);
  end
  else if AAnswer.Issues = nil then
  begin
    Result := TAtlasUnitIssueTexts.Fmt(TAtlasUnitIssueTextId.ListNone, [AUnit]);
  end
  else if Length(AAnswer.Issues) < cMaxIssues then
  begin
    Result := TAtlasUnitIssueTexts.Fmt(TAtlasUnitIssueTextId.ListFound, [AUnit, Length(AAnswer.Issues)]);
  end
  else
  begin
    Result := TAtlasUnitIssueTexts.Fmt(TAtlasUnitIssueTextId.ListFirst, [AUnit, cMaxIssues]);
  end;
end;

procedure TAtlasIdeUnitIssues.ShowList(const ATarget: TAtlasTrackerTarget; const AUnit: string;
  const AAnswer: TAnswer);
var
  mRows: TArray<TAtlasResultIssue>;
  mIndex: Integer;
begin
  FTarget := ATarget;
  FKeys := nil;
  SetLength(FKeys, Length(AAnswer.Issues));
  mRows := nil;
  SetLength(mRows, Length(AAnswer.Issues));
  for mIndex := 0 to High(AAnswer.Issues) do
  begin
    FKeys[mIndex] := AAnswer.Issues[mIndex].Key;
    mRows[mIndex].Id := mIndex;
    mRows[mIndex].Text := Trim(AAnswer.Issues[mIndex].Key + ' ' + AAnswer.Issues[mIndex].Title);
  end;
  Dec(FNextList);
  FHooks.ShowList(TitleOf(AUnit, AAnswer), FNextList + 1, mRows);
end;

procedure TAtlasIdeUnitIssues.IssueOpen(AList, AId: Integer);
begin
  if (AList = FNextList + 1) and (AId >= 0) and (AId <= High(FKeys)) then
  begin
    FHooks.ShowIssue(FTarget, FKeys[AId]);
  end;
end;

end.
