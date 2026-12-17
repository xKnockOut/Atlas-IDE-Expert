/// <summary>Textbausteine des Kommentar-Editors auf der Seite Issue-Tracker: Tabelle, gewählte Zeile und
/// Knöpfe.</summary>
/// <remarks>
/// Textbausteine des Kommentar-Editors (#1278) auf der Seite Issue-Tracker:
/// Tabelle mit Name und Text, darunter die gewählte Zeile und die Knöpfe
/// „Hinzufügen“, „Entfernen“ und „Vorgaben“. Die Zeilen und alle Grenzen hält
/// TAtlasTrackerSnippetTable.</remarks>
unit Atlas.IDE.Tracker.Shell.SettingsSnippets;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.IDE.Tracker.Issues.SettingsTables,
  Atlas.IDE.Tracker.Shell.SettingsRows;

type
  /// <summary>Steuerelemente der Textbausteine.</summary>
  TAtlasTrackerSnippetsView = record
    List: TListView;
    Name: TEdit;
    Text: TMemo;
    Add: TButton;
    Remove: TButton;
    Defaults: TButton;
  end;

  TAtlasTrackerSnippetsPart = class(TAtlasTrackerSettingsPart)
  private
    FView: TAtlasTrackerSnippetsView;
    FAnchor: TWinControl;
    /// <summary>Zeilen und Grenzen der Textbausteine.</summary>
    function Table: TAtlasTrackerSnippetTable;
    /// <summary>Überschrift und Liste der Textbausteine anlegen.</summary>
    procedure BuildList;
    /// <summary>Felder Name und Text anlegen.</summary>
    procedure BuildFields;
    /// <summary>Knöpfe Hinzufügen, Entfernen und Vorgaben anlegen.</summary>
    procedure BuildButtons;
    /// <summary>Liste aus der Tabelle füllen.</summary>
    procedure FillList;
    /// <summary>Felder aus der gewählten Zeile füllen.</summary>
    procedure FillFields;
    /// <summary>Hat die Liste ein Fenster und eine Zeile zum gewählten Baustein?</summary>
    function ItemReady: Boolean;
    /// <summary>Gewählte Zeile der Liste übernehmen.</summary>
    procedure SelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Neuen Namen übernehmen.</summary>
    procedure NameChange(Sender: TObject);
    /// <summary>Neuen Text übernehmen.</summary>
    procedure TextChange(Sender: TObject);
    /// <summary>Neuen Baustein anlegen, solange die Grenze es erlaubt.</summary>
    procedure AddClick(Sender: TObject);
    /// <summary>Gewählten Baustein entfernen.</summary>
    procedure RemoveClick(Sender: TObject);
    /// <summary>Vorgaben wiederherstellen.</summary>
    procedure DefaultsClick(Sender: TObject);
  public
    /// <summary>Teil über die Zeilen und Tabellen.</summary>
    constructor Create(ARows: TAtlasTrackerSettingsRows; ATables: TAtlasTrackerSettingsTables);
    /// <summary>Liste, Felder und Knöpfe anlegen.</summary>
    procedure Build;
    /// <summary>Tabelle (mit Fenster) und Felder neu.</summary>
    procedure Refresh;
    /// <summary>Steuerelemente des Teils.</summary>
    property View: TAtlasTrackerSnippetsView read FView;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.CommentEditor,
  Atlas.IDE.Tracker.Shell.Texts,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist;

const
  cSnippetsRow = 100;
  cNameColumn = 200;
  cTextColumn = 330;
  cTextRow = 64;
  cTextSubItem = 0;

type
  TRows = TAtlasTrackerSettingsRows;

{ TAtlasTrackerSnippetsPart }

constructor TAtlasTrackerSnippetsPart.Create(ARows: TAtlasTrackerSettingsRows; ATables: TAtlasTrackerSettingsTables);
begin
  inherited Create(ARows, nil, ATables);
end;

function TAtlasTrackerSnippetsPart.Table: TAtlasTrackerSnippetTable;
begin
  Result := FTables.Snippets;
end;

procedure TAtlasTrackerSnippetsPart.BuildList;
begin
  FRows.AddTitle(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSnippetsTitle));
  FAnchor := FRows.AddKeyedPanel(cSnippetsRow, TAtlasTrackerSettingsTables.cSnippetsKey);
  // Die Zeilen brauchen ein Fenster: Refresh füllt sie (auch aus WindowReady).
  FView.List := FRows.AddList(FAnchor, SelectItem);
  FRows.AddColumn(FView.List, TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSnippetName), cNameColumn);
  FRows.AddColumn(FView.List, TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSnippetText), cTextColumn);
end;

procedure TAtlasTrackerSnippetsPart.BuildFields;
begin
  FView.Name := FRows.NewEdit(NameChange);
  FView.Name.MaxLength := TAtlasCommentSnippets.cMaxName;
  FRows.Attach(FRows.AddTallLabelled(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSnippetName),
    FView.Name, TRows.cRowHeight), FAnchor);
  FView.Text := TMemo.Create(FRows.Owner);
  FView.Text.MaxLength := TAtlasCommentSnippets.cMaxText;
  FView.Text.ScrollBars := ssVertical;
  FView.Text.WantReturns := True;
  FView.Text.OnChange := TextChange;
  FRows.Attach(FRows.AddTallLabelled(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSnippetText),
    FView.Text, cTextRow), FAnchor);
end;

procedure TAtlasTrackerSnippetsPart.BuildButtons;
var
  mPanel: TWinControl;
  mLeft: Integer;
begin
  mPanel := FRows.AddPanel(TRows.cButtonRow);
  mLeft := 0;
  FView.Add := FRows.AddButton(mPanel, mLeft, TRows.cButtonWidth,
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSnippetAdd), AddClick);
  Inc(mLeft, TRows.cButtonWidth + TRows.cButtonGap);
  FView.Remove := FRows.AddButton(mPanel, mLeft, TRows.cButtonWidth,
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSnippetRemove), RemoveClick);
  Inc(mLeft, TRows.cButtonWidth + TRows.cButtonGap);
  FView.Defaults := FRows.AddButton(mPanel, mLeft, TRows.cButtonWidth,
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSnippetDefaults), DefaultsClick);
  FRows.Attach(mPanel, FAnchor);
  FRows.AddHint(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSnippetsHint), FAnchor);
end;

procedure TAtlasTrackerSnippetsPart.FillList;
var
  mSnippet: TAtlasCommentSnippet;
  mItem: TListItem;
begin
  FFilling := True;
  FView.List.Items.BeginUpdate;
  try
    FView.List.Items.Clear;
    for mSnippet in Table.Items do
    begin
      mItem := FView.List.Items.Add;
      mItem.Caption := mSnippet.Name;
      mItem.SubItems.Add(TAtlasTrackerSnippetTable.Line(mSnippet.Text));
    end;
    if Table.Selected >= 0 then
    begin
      TAtlasListRows.SelectRowIn(FView.List, Table.Selected);
    end;
  finally
    FView.List.Items.EndUpdate;
    FFilling := False;
  end;
  TAtlasListView.ResortList(FView.List);
end;

procedure TAtlasTrackerSnippetsPart.FillFields;
var
  mEditable: Boolean;
begin
  mEditable := Table.Editable;
  FFilling := True;
  try
    FView.Name.Text := '';
    FView.Text.Text := '';
    if mEditable then
    begin
      FView.Name.Text := Table.Items[Table.Selected].Name;
      FView.Text.Text := AdjustLineBreaks(Table.Items[Table.Selected].Text, tlbsCRLF);
    end;
  finally
    FFilling := False;
  end;
  // Über Allow: Sonst schaltet der Hauptschalter die Felder wieder frei.
  FRows.Allow(FView.Name, mEditable);
  FRows.Allow(FView.Text, mEditable);
  FRows.Allow(FView.Remove, mEditable);
  FRows.Allow(FView.Add, Table.CanAdd);
end;

function TAtlasTrackerSnippetsPart.ItemReady: Boolean;
begin
  Result := FRows.ListReady(FView.List) and (Table.Selected < FView.List.Items.Count);
end;

procedure TAtlasTrackerSnippetsPart.SelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  TakeSelection(Item, Selected, Table.Select, FillFields);
end;

procedure TAtlasTrackerSnippetsPart.NameChange(Sender: TObject);
begin
  if FFilling or not Table.Editable then
  begin
    Exit;
  end;
  Table.SetName(FView.Name.Text);
  if ItemReady then
  begin
    TAtlasListRows.SetRowCell(FView.List, Table.Selected, 0, FView.Name.Text);
  end;
end;

procedure TAtlasTrackerSnippetsPart.TextChange(Sender: TObject);
var
  mItem: TListItem;
begin
  if FFilling or not Table.Editable then
  begin
    Exit;
  end;
  Table.SetText(FView.Text.Text);
  if ItemReady then
  begin
    mItem := TAtlasListRows.FindRow(FView.List, Table.Selected);
    if (mItem <> nil) and (mItem.SubItems.Count > cTextSubItem) then
    begin
      mItem.SubItems[cTextSubItem] := TAtlasTrackerSnippetTable.Line(Table.Items[Table.Selected].Text);
    end;
  end;
end;

procedure TAtlasTrackerSnippetsPart.AddClick(Sender: TObject);
begin
  if not Table.CanAdd then
  begin
    Exit;
  end;
  // Ohne Text wird der Baustein nicht gespeichert (TAtlasCommentSnippets.Parse lässt ihn fallen).
  Table.Add(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSnippetNew));
  Refresh;
  TRows.Focus(FView.Name);
end;

procedure TAtlasTrackerSnippetsPart.RemoveClick(Sender: TObject);
begin
  RemoveSelected(Table.Editable, Table.Remove, Refresh);
end;

procedure TAtlasTrackerSnippetsPart.DefaultsClick(Sender: TObject);
begin
  Table.Defaults;
  Refresh;
end;

procedure TAtlasTrackerSnippetsPart.Build;
begin
  BuildList;
  BuildFields;
  BuildButtons;
end;

procedure TAtlasTrackerSnippetsPart.Refresh;
begin
  if FView.List = nil then
  begin
    Exit;
  end;
  if FRows.ListReady(FView.List) then
  begin
    FillList;
  end;
  FillFields;
end;

end.
