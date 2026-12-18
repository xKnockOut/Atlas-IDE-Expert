/// <summary>Fundstellen im Ergebnisfenster nach Unit gruppiert, sichere und erschlossene Treffer getrennt.</summary>
/// <remarks>
/// Fundstellen im Ergebnisfenster (#400): nach Unit gruppiert, je Zeile „Zeile: Text“, alle Gruppen aufgeklappt.
/// Verwendungen mit erschlossenen Treffern (#1119) stehen in zwei Abschnitten, „Sicher (n)“ und „Erschlossen (n) ·
/// vor dem Umbenennen prüfen“, darin nach Unit gruppiert; erschlossene Zeilen tragen ≈ und ihren Grund, der Hinweis
/// unter der Maus erklärt ihn. „Nur sichere“ in der Titelzeile blendet die erschlossenen aus.
/// Tragen die Verwendungen eine Zugriffsart (#2994), steht sie hinter der Zeilennummer („12 [write]: …“), und die
/// Umschalter „Lesen (n)“, „Schreiben (n)“, „Aufrufe (n)“ in der Titelzeile blenden die Arten aus; Typverweise und
/// unklare Stellen bleiben immer sichtbar.</remarks>
unit Atlas.IDE.Base.Platform.Results.Entries;

interface

uses
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Base.Platform.Results.View;

type
  TAtlasResultsEntriesPart = class(TAtlasResultsPart)
  private type
    TRated = record
      Title: string;
      Entries: TArray<TAtlasResultEntry>;
      SureCaption: string;
      InferredCaption: string;
    end;
  private
    FOnlySure: TCheckBox;
    FAccess: array[TAtlasAccessGroup] of TCheckBox;
    FRated: TRated;
    /// <summary>Zeigt die bewerteten Fundstellen nach Filter und Zugriffsart.</summary>
    procedure RenderRated;
    /// <summary>Zeigt die Umschalter der Zugriffsart mit ihren Zahlen, wenn AEntries Zugriffsarten haben.</summary>
    procedure ShowAccess(const AEntries: TArray<TAtlasResultEntry>);
    /// <summary>Gewählte Zugriffsarten.</summary>
    function ShownAccess: TAtlasAccessGroups;
    /// <summary>Hängt einen Abschnitt ACaption mit den nach Unit gruppierten AEntries an.</summary>
    procedure AddSection(const ACaption: string; const AEntries: TArray<TAtlasResultEntry>);
    /// <summary>Filter „Nur sichere“ oder eine Zugriffsart umgeschaltet: neu zeigen.</summary>
    procedure OnlySureClick(Sender: TObject);
  protected
    procedure Reset; override;
  public
    /// <summary>Teil der Ansicht AView mit dem Filter in der Titelzeile.</summary>
    constructor Create(AView: TAtlasResultsView);
    /// <summary>Fundstellen unter AParent, je Unit eine aufgeklappte Gruppe.</summary>
    procedure AddGroups(AParent: TTreeNode; const AGroups: TArray<TAtlasResultGroup>);
    /// <summary>Fundstellen nach Unit gruppiert; alle Gruppen aufgeklappt.</summary>
    procedure Show(const ATitle: string; const AGroups: TArray<TAtlasResultGroup>);
    /// <summary>Fundstellen nach Treffersicherheit (#1119): ohne erschlossene wie Show; sonst zwei Abschnitte mit
    /// ASureCaption bzw. AInferredCaption (Format mit der Anzahl), darin nach Unit gruppiert.</summary>
    procedure ShowRated(const ATitle: string; const AEntries: TArray<TAtlasResultEntry>;
      const ASureCaption, AInferredCaption: string);
    /// <summary>„Nur sichere“ (#1119); sichtbar, solange erschlossene Treffer da sind.</summary>
    property OnlySure: TCheckBox read FOnlySure;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Atlas.Plugin.Results.Strings,
  Atlas.Plugin.Results.Texts;

const
  /// <summary>Breite des Häkchens „Nur sichere“ bei 96 dpi.</summary>
  cOnlySureWidth = 110;
  /// <summary>Breite eines Umschalters der Zugriffsart (#2994) bei 96 dpi, Platz für „Schreiben (999)“.</summary>
  cAccessWidth = 110;
  cAccessCaptions: array[TAtlasAccessGroup] of TAtlasResultsTextId = (TAtlasResultsTextId.ResultsAccessReads,
    TAtlasResultsTextId.ResultsAccessWrites, TAtlasResultsTextId.ResultsAccessCalls);

{ TAtlasResultsEntriesPart }

constructor TAtlasResultsEntriesPart.Create(AView: TAtlasResultsView);
var
  mGroup: TAtlasAccessGroup;
begin
  inherited Create(AView);
  // Filter „Nur sichere“ (#1119), rechts in der Titelzeile.
  FOnlySure := TAtlasResultsControls.Check(AView.Host, AView.Header, alRight, cOnlySureWidth,
    TAtlasResultsStrings.Text(TAtlasResultsTextId.ResultsOnlySure), OnlySureClick);
  FOnlySure.Visible := False;
  // Umschalter der Zugriffsart (#2994), ebenfalls rechts; alle an.
  for mGroup := Low(TAtlasAccessGroup) to High(TAtlasAccessGroup) do
  begin
    FAccess[mGroup] := TAtlasResultsControls.Check(AView.Host, AView.Header, alRight, cAccessWidth,
      TAtlasResultsStrings.Fmt(cAccessCaptions[mGroup], [0]), OnlySureClick);
    FAccess[mGroup].Checked := True;
    FAccess[mGroup].Visible := False;
  end;
end;

procedure TAtlasResultsEntriesPart.Reset;
var
  mGroup: TAtlasAccessGroup;
begin
  FOnlySure.Visible := False;
  for mGroup := Low(TAtlasAccessGroup) to High(TAtlasAccessGroup) do
  begin
    FAccess[mGroup].Visible := False;
  end;
end;

function TAtlasResultsEntriesPart.ShownAccess: TAtlasAccessGroups;
var
  mGroup: TAtlasAccessGroup;
begin
  Result := [];
  for mGroup := Low(TAtlasAccessGroup) to High(TAtlasAccessGroup) do
  begin
    if FAccess[mGroup].Checked then
    begin
      Include(Result, mGroup);
    end;
  end;
end;

procedure TAtlasResultsEntriesPart.ShowAccess(const AEntries: TArray<TAtlasResultEntry>);
var
  mGroup: TAtlasAccessGroup;
  mVisible: Boolean;
begin
  // Nach View.Clear: Reset hat die Umschalter ausgeblendet. Die Zahlen gelten für alle Verwendungen.
  mVisible := TAtlasResults.HasAccess(AEntries);
  for mGroup := Low(TAtlasAccessGroup) to High(TAtlasAccessGroup) do
  begin
    FAccess[mGroup].Caption := TAtlasResultsStrings.Fmt(cAccessCaptions[mGroup],
      [TAtlasResults.AccessCount(AEntries, mGroup)]);
    FAccess[mGroup].Visible := mVisible;
  end;
end;

procedure TAtlasResultsEntriesPart.RenderRated;
var
  mEntries, mSure, mInferred: TArray<TAtlasResultEntry>;
  mEntry: TAtlasResultEntry;
begin
  mEntries := FRated.Entries;
  if TAtlasResults.HasAccess(mEntries) then
  begin
    mEntries := TAtlasResults.OfAccess(mEntries, ShownAccess);
  end;
  mSure := TAtlasResults.SureOnly(mEntries);
  mInferred := nil;
  for mEntry in mEntries do
  begin
    if mEntry.Confidence.Inferred then
    begin
      mInferred := mInferred + [mEntry];
    end;
  end;
  if (Length(mInferred) = 0) and (TAtlasResults.InferredCount(FRated.Entries) = 0) then
  begin
    Show(FRated.Title, TAtlasResults.Group(mEntries));
    ShowAccess(FRated.Entries);
    Exit;
  end;
  View.Clear(FRated.Title);
  FOnlySure.Visible := True;
  View.Tree.Items.BeginUpdate;
  try
    if FOnlySure.Checked then
    begin
      AddGroups(nil, TAtlasResults.Group(mSure));
    end
    else
    begin
      AddSection(FRated.SureCaption, mSure);
      AddSection(FRated.InferredCaption, mInferred);
    end;
  finally
    View.Tree.Items.EndUpdate;
  end;
  ShowAccess(FRated.Entries);
  View.Select(nil);
end;

procedure TAtlasResultsEntriesPart.AddSection(const ACaption: string; const AEntries: TArray<TAtlasResultEntry>);
var
  mSection: TTreeNode;
begin
  mSection := View.AddNode(nil, Format(ACaption, [Length(AEntries)]),
    TAtlasResultsNode.Create(TAtlasResultsNodeKind.Placeholder));
  AddGroups(mSection, TAtlasResults.Group(AEntries));
  mSection.Expand(False);
end;

procedure TAtlasResultsEntriesPart.OnlySureClick(Sender: TObject);
begin
  // Auch die Umschalter der Zugriffsart (#2994).
  // Clear blendet den Filter aus und RenderRated wieder ein; Checked bleibt.
  if Length(FRated.Entries) > 0 then
  begin
    RenderRated;
  end;
end;

procedure TAtlasResultsEntriesPart.AddGroups(AParent: TTreeNode; const AGroups: TArray<TAtlasResultGroup>);
var
  mGroup: TAtlasResultGroup;
  mEntry: TAtlasResultEntry;
  mData: TAtlasResultsNode;
  mGroupNode: TTreeNode;
begin
  for mGroup in AGroups do
  begin
    mData := TAtlasResultsNode.Create(TAtlasResultsNodeKind.Group);
    mData.FileName := mGroup.FileName;
    mGroupNode := View.AddNode(AParent, mGroup.Caption, mData);
    for mEntry in mGroup.Entries do
    begin
      mData := TAtlasResultsNode.Place(TAtlasResultsNodeKind.Entry, mEntry.FileName, mEntry.Line, mEntry.Character);
      mData.Hint := mEntry.Confidence.Explanation;
      View.AddNode(mGroupNode, TAtlasResultsTexts.EntryText(mEntry), mData);
    end;
    mGroupNode.Expand(False);
  end;
end;

procedure TAtlasResultsEntriesPart.Show(const ATitle: string; const AGroups: TArray<TAtlasResultGroup>);
begin
  View.Clear(ATitle);
  View.Tree.Items.BeginUpdate;
  try
    AddGroups(nil, AGroups);
  finally
    View.Tree.Items.EndUpdate;
  end;
  View.Select(nil);
end;

procedure TAtlasResultsEntriesPart.ShowRated(const ATitle: string; const AEntries: TArray<TAtlasResultEntry>;
  const ASureCaption, AInferredCaption: string);
begin
  FRated.Title := ATitle;
  FRated.Entries := AEntries;
  FRated.SureCaption := ASureCaption;
  FRated.InferredCaption := AInferredCaption;
  RenderRated;
end;

end.
