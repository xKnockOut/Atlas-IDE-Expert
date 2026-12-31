/// <summary>Klappliste der Abfragen in „Meine Issues“: eigene, gespeicherte des Trackers, übernehmen.</summary>
/// <remarks>
/// Eigene Abfragen wie bisher (#1262). Hat der Tracker gespeicherte Suchen
/// (#2439), stehen sie dahinter unter „Aus YouTrack“ mit „meine“ bzw.
/// „geteilt“; das Untermenü „In Atlas übernehmen“ macht aus einer davon eine
/// eigene Abfrage. Ein Untermenü statt eines Rechtsklicks: Menüeinträge der
/// VCL melden keinen Rechtsklick, und mit der Tastatur ginge er auch nicht.
/// Jeder Eintrag merkt sich die Kennung seiner Abfrage; so trifft er auch dann
/// die richtige, wenn neue Suchen eintreffen, während das Menü offen ist.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryMenu;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Menus,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

type
  /// <summary>Was die Einträge auslösen; alle Felder sind gesetzt.</summary>
  TAtlasIssuesQueryActions = record
    /// <summary>Abfrage mit dieser Kennung wählen.</summary>
    Select: TProc<string>;
    /// <summary>Gespeicherte Suche mit dieser Kennung übernehmen.</summary>
    TakeOver: TProc<string>;
    /// <summary>„Zusätzlich filtern …“: Zeile dafür öffnen.</summary>
    Narrow: TProc;
    /// <summary>„Abfragen bearbeiten …“.</summary>
    Edit: TProc;
  end;

  /// <summary>Füllt das Menü und leitet Klicks weiter.</summary>
  TAtlasIssuesQueryMenu = class
  private
    /// <summary>Menü; gehört dem Besitzer der Ansicht.</summary>
    FMenu: TPopupMenu;
    /// <summary>Aktionen der Einträge.</summary>
    FActions: TAtlasIssuesQueryActions;
    /// <summary>Kennungen der Abfragen; Tag der Einträge ist der Index.</summary>
    FKeys: TArray<string>;
    /// <summary>Abfrage gewählt.</summary>
    procedure SelectClick(Sender: TObject);
    /// <summary>Gespeicherte Suche übernehmen.</summary>
    procedure TakeOverClick(Sender: TObject);
    /// <summary>„Zusätzlich filtern …“.</summary>
    procedure NarrowClick(Sender: TObject);
    /// <summary>„Abfragen bearbeiten …“.</summary>
    procedure EditClick(Sender: TObject);
    /// <summary>Kennung zum Eintrag Sender; '' ohne.</summary>
    function KeyOf(Sender: TObject): string;
    /// <summary>Eintrag ACaption unter AParent mit AOnClick; ohne AOnClick eine Überschrift.</summary>
    function Add(AParent: TMenuItem; const ACaption: string; AOnClick: TNotifyEvent): TMenuItem;
    /// <summary>Eigene (ASaved False) bzw. gespeicherte Abfragen von AView.</summary>
    procedure AddQueries(const AView: TAtlasIssuesView; ASaved: Boolean);
    /// <summary>Untermenü „In Atlas übernehmen“ mit den gespeicherten Suchen von AView.</summary>
    procedure AddTakeOver(const AView: TAtlasIssuesView);
  public
    /// <summary>Leeres Menü im Besitz von AOwner.</summary>
    constructor Create(AOwner: TComponent; const AActions: TAtlasIssuesQueryActions);
    /// <summary>Einträge nach AView neu bilden.</summary>
    procedure Fill(const AView: TAtlasIssuesView);
    /// <summary>Menü unter AControl aufklappen.</summary>
    procedure PopupBelow(AControl: TControl);
    /// <summary>Das Menü.</summary>
    property Menu: TPopupMenu read FMenu;
  end;

implementation

uses
  Atlas.Vcl.Controls.Menus,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Text,
  Atlas.IDE.Tracker.Issues.Hosting.QueryTexts,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  /// <summary>Beschriftung einer Trennlinie.</summary>
  cMenuLine = '-';

/// <summary>AText als Beschriftung: „&amp;“ ist kein Tastenkürzel.</summary>
function Plain(const AText: string): string;
begin
  Result := AText.Replace('&', '&&');
end;

{ TAtlasIssuesQueryMenu }

constructor TAtlasIssuesQueryMenu.Create(AOwner: TComponent; const AActions: TAtlasIssuesQueryActions);
begin
  inherited Create;
  FActions := AActions;
  FMenu := TPopupMenu.Create(AOwner);
end;

function TAtlasIssuesQueryMenu.KeyOf(Sender: TObject): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := TMenuItem(Sender).Tag;
  if (mIndex >= 0) and (mIndex <= High(FKeys)) then
  begin
    Result := FKeys[mIndex];
  end;
end;

procedure TAtlasIssuesQueryMenu.SelectClick(Sender: TObject);
begin
  FActions.Select(KeyOf(Sender));
end;

procedure TAtlasIssuesQueryMenu.TakeOverClick(Sender: TObject);
begin
  FActions.TakeOver(KeyOf(Sender));
end;

procedure TAtlasIssuesQueryMenu.NarrowClick(Sender: TObject);
begin
  FActions.Narrow();
end;

procedure TAtlasIssuesQueryMenu.EditClick(Sender: TObject);
begin
  FActions.Edit();
end;

function TAtlasIssuesQueryMenu.Add(AParent: TMenuItem; const ACaption: string; AOnClick: TNotifyEvent): TMenuItem;
begin
  Result := TMenuItem.Create(FMenu);
  Result.Caption := ACaption;
  Result.Enabled := Assigned(AOnClick) or (ACaption = cMenuLine);
  Result.OnClick := AOnClick;
  AParent.Add(Result);
end;

procedure TAtlasIssuesQueryMenu.AddQueries(const AView: TAtlasIssuesView; ASaved: Boolean);
var
  mIndex, mCount: Integer;
  mItem: TMenuItem;
begin
  for mIndex := 0 to High(AView.Queries) do
  begin
    if AView.Queries[mIndex].IsSaved <> ASaved then
    begin
      Continue;
    end;
    mCount := -1;
    if mIndex <= High(AView.QueryCounts) then
    begin
      mCount := AView.QueryCounts[mIndex];
    end;
    mItem := Add(FMenu.Items, Plain(TAtlasTrackerIssuesText.QueryCaption(AView.Queries[mIndex].Name, mCount,
      AView.QueryCountsExact) + TAtlasTrackerIssuesText.OwnerMark(AView.Queries[mIndex])), SelectClick);
    mItem.RadioItem := True;
    mItem.Checked := mIndex = AView.QueryIndex;
    mItem.Tag := mIndex;
  end;
end;

procedure TAtlasIssuesQueryMenu.AddTakeOver(const AView: TAtlasIssuesView);
var
  mParent: TMenuItem;
  mIndex: Integer;
begin
  mParent := Add(FMenu.Items, TAtlasQueryMenuStrings.Text(TAtlasQueryMenuTextId.TakeOver), nil);
  mParent.Enabled := True;
  mParent.Hint := TAtlasQueryMenuStrings.Text(TAtlasQueryMenuTextId.TakeOverHint);
  for mIndex := 0 to High(AView.Queries) do
  begin
    if AView.Queries[mIndex].IsSaved then
    begin
      Add(mParent, Plain(AView.Queries[mIndex].Name), TakeOverClick).Tag := mIndex;
    end;
  end;
end;

procedure TAtlasIssuesQueryMenu.Fill(const AView: TAtlasIssuesView);
var
  mIndex, mSaved: Integer;
begin
  FMenu.Items.Clear;
  SetLength(FKeys, Length(AView.Queries));
  mSaved := 0;
  for mIndex := 0 to High(AView.Queries) do
  begin
    FKeys[mIndex] := AView.Queries[mIndex].Key;
    Inc(mSaved, Ord(AView.Queries[mIndex].IsSaved));
  end;
  if mSaved > 0 then
  begin
    Add(FMenu.Items, TAtlasQueryMenuStrings.Text(TAtlasQueryMenuTextId.OwnGroup), nil);
  end;
  AddQueries(AView, False);
  if mSaved > 0 then
  begin
    Add(FMenu.Items, cMenuLine, nil);
    Add(FMenu.Items, TAtlasQueryMenuStrings.Fmt(TAtlasQueryMenuTextId.SavedGroup, [AView.Tracker]), nil);
    AddQueries(AView, True);
  end;
  Add(FMenu.Items, cMenuLine, nil);
  if AView.CanNarrow then
  begin
    Add(FMenu.Items, TAtlasQueryMenuStrings.Text(TAtlasQueryMenuTextId.Narrow), NarrowClick);
  end;
  if mSaved > 0 then
  begin
    AddTakeOver(AView);
  end;
  Add(FMenu.Items, TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesQueriesEdit), EditClick);
end;

procedure TAtlasIssuesQueryMenu.PopupBelow(AControl: TControl);
begin
  TAtlasMenus.PopupBelow(FMenu, AControl);
end;

end.
