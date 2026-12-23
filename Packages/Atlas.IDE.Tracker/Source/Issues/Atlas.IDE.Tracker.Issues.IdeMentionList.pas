/// <summary>Befehl „Offene Issues zu dieser Unit“: Liste im Ergebnisfenster, Klick öffnet das Issue, Doppelklick die
/// Stelle.</summary>
/// <remarks>
/// Zu Atlas.IssueMentions und „Anzeigen“ in der Leiste (#2139). Je Issue eine Zeile mit
/// den genannten Stellen darunter. Fehlen Issues oder Zuordnung noch, sagt das der
/// Titel; Refresh trägt die Liste nach, sobald sie da ist, ohne das Fenster nach vorn
/// zu holen, und lässt es in Ruhe, wenn es inzwischen etwas anderes zeigt. Eine
/// ausgeblendete Unit bekommt mit dem Befehl ihre Leiste zurück. Ergebnisfenster, Vorschau und Editor kommen über
/// Hooks; Listen des Befehls haben negative Nummern (die der Zeilenhistorie positive).
/// Gesichert über TAtlasFeature.IssueMentions. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.IdeMentionList;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Mentions;

type
  /// <summary>Liste AList mit Titel und Zeilen im Ergebnisfenster zeigen.</summary>
  TAtlasMentionShowList = reference to procedure(const ATitle: string; AList: Integer;
    const AIssues: TArray<TAtlasResultIssue>);

  /// <summary>Was der Befehl von Dienst, Ergebnisfenster, Vorschau und Editor braucht; die Shell setzt alles.
  /// </summary>
  TAtlasMentionListHooks = record
    /// <summary>Nennungen; liefert nil, wenn die Funktion aus ist.</summary>
    Mentions: TFunc<IAtlasIssueMentions>;
    /// <summary>Liste zeigen; holt das Ergebnisfenster nach vorn.</summary>
    ShowList: TAtlasMentionShowList;
    /// <summary>Gezeigte Liste ersetzen, ohne das Fenster anzulegen oder nach vorn zu holen.</summary>
    FillList: TAtlasMentionShowList;
    /// <summary>Steht die Liste mit dieser Nummer noch im Ergebnisfenster?</summary>
    IsShown: TFunc<Integer, Boolean>;
    /// <summary>Issue in der Vorschau bzw. im Browser zeigen.</summary>
    ShowIssue: TProc<TAtlasTrackerTarget, string>;
    /// <summary>Text einer Datei: offener Puffer, sonst von der Platte.</summary>
    TextOf: TFunc<string, string>;
    /// <summary>Datei an der Zeile (ab 1) zeigen.</summary>
    GoToLine: TProc<string, Integer>;
  end;

  /// <summary>Zeigt die Liste und führt ihre Klicks aus.</summary>
  TAtlasIdeMentionList = class
  private
    FHooks: TAtlasMentionListHooks;
    /// <summary>Nummer der letzten Liste (negativ); 0 ohne.</summary>
    FList: Integer;
    /// <summary>Datei, zu der die Liste gehört.</summary>
    FFileName: string;
    /// <summary>Tracker der Kennungen in FKeys.</summary>
    FTarget: TAtlasTrackerTarget;
    /// <summary>Kennung je Zeile der Liste.</summary>
    FKeys: TArray<string>;
    /// <summary>Stellen aller Issues; ihre Nummer steht in der Zeile.</summary>
    FPlaces: TArray<TAtlasMentionPlace>;
    /// <summary>Die Liste sagt „werden noch geholt“ und kommt noch einmal.</summary>
    FWaiting: Boolean;
    /// <summary>Zeilen von AList für das Ergebnisfenster; merkt Kennungen und Stellen.</summary>
    function Take(const AList: TAtlasMentionList): TArray<TAtlasResultIssue>;
    /// <summary>Liste zu FFileName über AShow zeigen.</summary>
    procedure Present(const AMentions: IAtlasIssueMentions; const AShow: TAtlasMentionShowList);
  public
    /// <summary>AHooks: alle gesetzt.</summary>
    constructor Create(const AHooks: TAtlasMentionListHooks);
    /// <summary>Liste zu AFileName zeigen ('' = keine Datei im Editor) und ihre Leiste wieder einblenden.</summary>
    procedure Show(const AFileName: string);
    /// <summary>Stand geändert: eine wartende Liste nachtragen, solange das Fenster sie noch zeigt.</summary>
    procedure Refresh;
    /// <summary>Klick auf das Issue AId der Liste AList: in der Vorschau zeigen.</summary>
    procedure IssueOpen(AList, AId: Integer);
    /// <summary>Doppelklick auf die Stelle AId der Liste AList: im Editor zeigen.</summary>
    procedure PlaceOpen(AList, AId: Integer);
  end;

implementation

{ TAtlasIdeMentionList }

constructor TAtlasIdeMentionList.Create(const AHooks: TAtlasMentionListHooks);
begin
  inherited Create;
  FHooks := AHooks;
  FTarget := TAtlasTrackerTarget.Create('', '', '', '');
end;

function TAtlasIdeMentionList.Take(const AList: TAtlasMentionList): TArray<TAtlasResultIssue>;
var
  mRow, mPlace: Integer;
begin
  FKeys := nil;
  FPlaces := nil;
  Result := nil;
  SetLength(Result, Length(AList.Rows));
  for mRow := 0 to High(AList.Rows) do
  begin
    FKeys := FKeys + [AList.Rows[mRow].Key];
    Result[mRow].Id := mRow;
    Result[mRow].Text := AList.Rows[mRow].Text;
    SetLength(Result[mRow].Commits, Length(AList.Rows[mRow].Places));
    for mPlace := 0 to High(AList.Rows[mRow].Places) do
    begin
      Result[mRow].Commits[mPlace].Id := Length(FPlaces);
      Result[mRow].Commits[mPlace].Text := AList.Rows[mRow].Places[mPlace].Text;
      FPlaces := FPlaces + [AList.Rows[mRow].Places[mPlace]];
    end;
  end;
end;

procedure TAtlasIdeMentionList.Present(const AMentions: IAtlasIssueMentions; const AShow: TAtlasMentionShowList);
var
  mList: TAtlasMentionList;
begin
  mList := AMentions.ListOf(FFileName);
  FTarget := AMentions.Target;
  FWaiting := mList.Waiting;
  Dec(FList);
  AShow(mList.Title, FList, Take(mList));
end;

procedure TAtlasIdeMentionList.Show(const AFileName: string);
var
  mMentions: IAtlasIssueMentions;
begin
  mMentions := FHooks.Mentions();
  if mMentions = nil then
  begin
    Exit;
  end;
  FFileName := AFileName;
  mMentions.SetHidden(AFileName, False);
  Present(mMentions, FHooks.ShowList);
end;

procedure TAtlasIdeMentionList.Refresh;
var
  mMentions: IAtlasIssueMentions;
begin
  // Zeigt das Fenster inzwischen etwas anderes, gehört die späte Antwort nicht mehr hinein.
  FWaiting := FWaiting and FHooks.IsShown(FList);
  if not FWaiting then
  begin
    Exit;
  end;
  mMentions := FHooks.Mentions();
  // Fehlt immer noch etwas, bleibt die Liste stehen, wie sie ist.
  if (mMentions <> nil) and not mMentions.ListOf(FFileName).Waiting then
  begin
    Present(mMentions, FHooks.FillList);
  end;
end;

procedure TAtlasIdeMentionList.IssueOpen(AList, AId: Integer);
begin
  if (AList = FList) and (AId >= 0) and (AId <= High(FKeys)) then
  begin
    FHooks.ShowIssue(FTarget, FKeys[AId]);
  end;
end;

procedure TAtlasIdeMentionList.PlaceOpen(AList, AId: Integer);
var
  mMentions: IAtlasIssueMentions;
begin
  mMentions := FHooks.Mentions();
  if (mMentions <> nil) and (AList = FList) and (AId >= 0) and (AId <= High(FPlaces)) then
  begin
    FHooks.GoToLine(FFileName, mMentions.LineOf(FHooks.TextOf(FFileName), FPlaces[AId].Mention));
  end;
end;

end.
