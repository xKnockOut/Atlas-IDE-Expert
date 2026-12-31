/// <summary>Quelle der Auswahl in „Meine Issues“ (#3804) für Tests: ohne Netz und Dialog.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.TestSupport;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Contract.BulkPick,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Contract.Tags;

type
  /// <summary>Liefert je Zeile einen festen Tracker und merkt sich die Aufrufe.</summary>
  TFakeIssuesBulk = class(TInterfacedObject, IAtlasIssuesBulk)
  private
    /// <summary>issues.bulkCommands.</summary>
    FOffered: Boolean;
    /// <summary>Tracker je Zeile; fehlende Zeilen gehören zum ersten Tracker.</summary>
    FPlaces: TArray<string>;
    /// <summary>Wartende Antwort auf „Alle Treffer“; nil ohne.</summary>
    FDone: TAtlasPickHitsProc;
    /// <summary>Was der Dialog hinterlässt.</summary>
    FOutcome: TAtlasBulkResult;
    /// <summary>Aufrufe, je mit Semikolon.</summary>
    FLog: string;
    /// <summary>Tracker des letzten Aufrufs.</summary>
    FAskedPlace: string;
  public const
    /// <summary>Tracker der Zeilen ohne eigene Angabe.</summary>
    cPlace = 'github|beispiel/atlas';
  public
    /// <summary>Quelle, die Auswählen anbietet.</summary>
    constructor Create;
    /// <inheritdoc/>
    function Offered: Boolean;
    /// <inheritdoc/>
    function Rows(const AView: TAtlasIssuesView): TArray<TAtlasPickRow>;
    /// <inheritdoc/>
    procedure AllHits(const AProject, APlace: string; const ADone: TAtlasPickHitsProc);
    /// <inheritdoc/>
    function Apply(const AProject, APlace, ASource: string; const AIssues: TArray<TAtlasBulkIssue>):
      TAtlasBulkResult;
    /// <summary>Beantwortet „Alle Treffer“ mit den Kennungen AKeys (mit Komma) bzw. dem Grund AProblem.</summary>
    procedure Answer(const AKeys, AProblem: string);
    /// <summary>Liefert die Aufrufe seit dem letzten Mal.</summary>
    function TakeLog: string;
    /// <summary>Kennungen von AIssues mit Komma.</summary>
    class function KeysOf(const AIssues: TArray<TAtlasBulkIssue>): string; static;
    /// <summary>Tracker je Zeile.</summary>
    property Places: TArray<string> read FPlaces write FPlaces;
    /// <summary>Tracker, den „Alle Treffer“ bzw. der Dialog zuletzt bekam.</summary>
    property AskedPlace: string read FAskedPlace;
    /// <summary>issues.bulkCommands.</summary>
    property IsOffered: Boolean read FOffered write FOffered;
    /// <summary>Was der Dialog hinterlässt.</summary>
    property Outcome: TAtlasBulkResult read FOutcome write FOutcome;
  end;

  /// <summary>Werkzeuge mit fester Hilfe und festem Tracker.</summary>
  TFakeIssuesTools = class(TInterfacedObject, IAtlasIssuesTools)
  private
    /// <summary>Hilfe beim Tippen.</summary>
    FAssist: IAtlasQueryAssist;
    /// <summary>Adresse des Trackers.</summary>
    FUrl: string;
    /// <summary>Quelle der Auswahl.</summary>
    FBulk: IAtlasIssuesBulk;
  public
    /// <summary>Werkzeuge mit der Hilfe AAssist und dem Tracker unter AUrl.</summary>
    constructor Create(const AAssist: IAtlasQueryAssist; const AUrl: string);
    /// <inheritdoc/>
    procedure TakeOver(const AKey: string);
    /// <inheritdoc/>
    procedure Narrow(const AText: string);
    /// <inheritdoc/>
    function NarrowExample: string;
    /// <inheritdoc/>
    function Assist: IAtlasQueryAssist;
    /// <inheritdoc/>
    function AssistTarget(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <inheritdoc/>
    procedure EditQueries;
    /// <inheritdoc/>
    function FilterTag(const ATarget: TAtlasTrackerTarget; const ATag: TAtlasIssueTag): Boolean;
    /// <inheritdoc/>
    function StarOf(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): TAtlasTrackerStarState;
    /// <inheritdoc/>
    function Bulk: IAtlasIssuesBulk;
    /// <summary>Quelle der Auswahl; nil ohne.</summary>
    property Picking: IAtlasIssuesBulk read FBulk write FBulk;
  end;

implementation

uses
  System.SysUtils,
  DUnitX.TestFramework;

{ TFakeIssuesBulk }

constructor TFakeIssuesBulk.Create;
begin
  inherited Create;
  FOffered := True;
end;

function TFakeIssuesBulk.Offered: Boolean;
begin
  Result := FOffered;
end;

function TFakeIssuesBulk.Rows(const AView: TAtlasIssuesView): TArray<TAtlasPickRow>;
var
  mIndex: Integer;
  mPlace, mProject: string;
begin
  Result := nil;
  SetLength(Result, Length(AView.Items));
  for mIndex := 0 to High(Result) do
  begin
    mPlace := cPlace;
    mProject := AView.Project;
    if mIndex <= High(FPlaces) then
    begin
      // Ein Projekt hat genau einen Tracker.
      mPlace := FPlaces[mIndex];
      mProject := mProject + '@' + mPlace;
    end;
    Result[mIndex] := TAtlasPickRow.Create(mPlace, mProject, AView.Items[mIndex].Key, AView.Items[mIndex].Title);
  end;
end;

procedure TFakeIssuesBulk.AllHits(const AProject, APlace: string; const ADone: TAtlasPickHitsProc);
begin
  FAskedPlace := APlace;
  FLog := FLog + 'alle ' + AProject + ';';
  FDone := ADone;
end;

function TFakeIssuesBulk.Apply(const AProject, APlace, ASource: string;
  const AIssues: TArray<TAtlasBulkIssue>): TAtlasBulkResult;
begin
  FAskedPlace := APlace;
  FLog := FLog + 'dialog ' + AProject + ' „' + ASource + '“ ' + KeysOf(AIssues) + ';';
  Result := FOutcome;
end;

procedure TFakeIssuesBulk.Answer(const AKeys, AProblem: string);
var
  mKeys: TArray<string>;
  mIssues: TArray<TAtlasBulkIssue>;
  mIndex: Integer;
  mDone: TAtlasPickHitsProc;
begin
  mKeys := AKeys.Split([',']);
  mIssues := nil;
  SetLength(mIssues, Length(mKeys));
  for mIndex := 0 to High(mKeys) do
  begin
    mIssues[mIndex] := TAtlasBulkIssue.Create(mKeys[mIndex], 'Titel ' + mKeys[mIndex]);
  end;
  mDone := FDone;
  FDone := nil;
  mDone(mIssues, AProblem);
end;

function TFakeIssuesBulk.TakeLog: string;
begin
  Result := FLog;
  FLog := '';
end;

class function TFakeIssuesBulk.KeysOf(const AIssues: TArray<TAtlasBulkIssue>): string;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  mParts := nil;
  SetLength(mParts, Length(AIssues));
  for mIndex := 0 to High(AIssues) do
  begin
    mParts[mIndex] := AIssues[mIndex].Key;
  end;
  Result := string.Join(',', mParts);
end;

{ TFakeIssuesTools }

constructor TFakeIssuesTools.Create(const AAssist: IAtlasQueryAssist; const AUrl: string);
begin
  inherited Create;
  FAssist := AAssist;
  FUrl := AUrl;
end;

procedure TFakeIssuesTools.TakeOver(const AKey: string);
begin
  Assert.Fail('Die Leiste übernimmt nichts');
end;

procedure TFakeIssuesTools.Narrow(const AText: string);
begin
  Assert.Fail('Die Leiste geht über Apply');
end;

function TFakeIssuesTools.NarrowExample: string;
begin
  Result := 'tag: Release';
end;

function TFakeIssuesTools.Assist: IAtlasQueryAssist;
begin
  Result := FAssist;
end;

function TFakeIssuesTools.AssistTarget(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  ATarget := TAtlasTrackerTarget.Create('youtrack', FUrl, 'ATL', '');
  Result := True;
end;

function TFakeIssuesTools.Bulk: IAtlasIssuesBulk;
begin
  Result := FBulk;
end;

procedure TFakeIssuesTools.EditQueries;
begin
  Assert.Fail('Die Leiste bearbeitet nichts');
end;

function TFakeIssuesTools.FilterTag(const ATarget: TAtlasTrackerTarget; const ATag: TAtlasIssueTag): Boolean;
begin
  Result := False;
  Assert.Fail('Die Leiste kennt keine Tags');
end;

function TFakeIssuesTools.StarOf(const AView: TAtlasIssuesView;
  const AIssue: TAtlasTrackerIssue): TAtlasTrackerStarState;
begin
  Result := Default(TAtlasTrackerStarState);
  Assert.Fail('Die Leiste kennt keinen Stern');
end;

end.
