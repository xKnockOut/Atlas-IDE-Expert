/// <summary>Dialog „Arbeitskopien vorschlagen“ (#1929), reine VCL.</summary>
/// <remarks>
///   Arbeitskopien vorschlagen – YouTrack · KASSE
///   Gefunden in … Häkchen setzen, dann „Übernehmen“.
///   [x] D:\SVN\Kasse\trunk          svn  Arbeitskopie von Kasse.groupproj
///   [x] D:\SVN\Basis\Packages\trunk svn  svn:externals in D:\SVN\Kasse\trunk
///   [ ] D:\Kunden\Kasse\Fremd\Lib   git  Projekt der Gruppe: Kasse.groupproj
///                                      [Übernehmen] [Abbrechen]
/// Basis TAtlasDialog (Thema, Schrift, Knopfleiste). Die Suche startet die Shell
/// (Atlas.IDE.Tracker.Shell.PathSuggestions) im Hintergrund; ihr Ergebnis kommt über Fill, solange der Dialog offen ist
/// (IAtlasTrackerPathsAlive). Ohne Fund steht dort „Nichts gefunden – Ordner selbst wählen …“; der Knopf schließt mit
/// Browse, „Ordner hinzufügen …“ übernimmt dann.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.SuggestDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Tracker.Issues.Contract.Paths;

type
  /// <summary>Lebt der Empfänger noch? Eine Arbeit im Hintergrund hält die Marke, nicht den Empfänger.</summary>
  IAtlasTrackerPathsAlive = interface
    ['{5B7D2E91-0C4A-4F38-9E6B-A12C3D4E5F60}']
    /// <summary>Besteht der Dialog bzw. die Einstellungsseite noch?</summary>
    function Alive: Boolean;
    /// <summary>Als beendet markieren: Alive liefert danach False.</summary>
    procedure Release;
  end;

  TAtlasTrackerPathsAlive = class(TInterfacedObject, IAtlasTrackerPathsAlive)
  private
    FAlive: Boolean;
  public
    /// <summary>Lebt, bis Release gerufen wird.</summary>
    constructor Create;
    /// <inheritdoc/>
    function Alive: Boolean;
    /// <inheritdoc/>
    procedure Release;
  end;

  /// <summary>Ergebnis der Suche an den Dialog.</summary>
  TAtlasTrackerSuggestFill = TProc<TArray<TAtlasTrackerPathSuggestion>>;
  /// <summary>Suche starten; AFill danach im Hauptthread.</summary>
  TAtlasTrackerSuggestStart = reference to procedure(const AFill: TAtlasTrackerSuggestFill);

{$SCOPEDENUMS ON}
  TAtlasTrackerSuggestAnswer = (Cancel, Apply, Browse);
{$SCOPEDENUMS OFF}

  TAtlasTrackerSuggestDialog = class(TAtlasDialog)
  public const
    cDialogWidth = 720;
    cListHeight = 220;
    cPathWidth = 300;
    cKindWidth = 50;
    cWhyWidth = 320;
  private
    FIntro: TLabel;
    FList: TListView;
    FNote: TLabel;
    FBrowse: TButton;
    FApply: TButton;
    FCancel: TButton;
    FItems: TArray<TAtlasTrackerPathSuggestion>;
    /// <summary>Schalter anlegen.</summary>
    procedure AddButtons;
    /// <summary>Spalte ACaption der Breite AWidth anlegen.</summary>
    procedure AddColumn(const ACaption: string; AWidth: Integer);
  public
    /// <summary>Dialog für den Tracker ATitle.</summary>
    constructor CreateDialog(AOwner: TComponent; const ATitle: string);
    /// <summary>Funde zeigen (ersetzt die Liste); ohne Fund den Hinweis mit „Ordner selbst wählen …“.</summary>
    procedure Fill(const AItems: TArray<TAtlasTrackerPathSuggestion>);
    /// <summary>Angehakte Ordner in Reihenfolge der Liste.</summary>
    function CheckedFolders: TArray<string>;
    /// <summary>Text der Spalte „Warum vorgeschlagen“.</summary>
    class function WhyText(const AItem: TAtlasTrackerPathSuggestion): string; static;
    /// <summary>Modal zeigen; AStart sucht im Hintergrund. Apply mit den angehakten Ordnern (mindestens einer),
    /// Browse nach „Ordner selbst wählen …“.</summary>
    class function Execute(const ATitle: string; const AStart: TAtlasTrackerSuggestStart;
      out APaths: TArray<string>): TAtlasTrackerSuggestAnswer; static;
    /// <summary>Liste der Vorschläge.</summary>
    property List: TListView read FList;
    /// <summary>Hinweis.</summary>
    property Note: TLabel read FNote;
    /// <summary>Knopf „Nichts gefunden – Ordner selbst wählen …“.</summary>
    property BrowseButton: TButton read FBrowse;
    /// <summary>Schalter Übernehmen.</summary>
    property ApplyButton: TButton read FApply;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Vcl.Theme.Scaling;

const
  cGap = 10;
  cBrowseResult = mrRetry;

{ TAtlasTrackerPathsAlive }

constructor TAtlasTrackerPathsAlive.Create;
begin
  inherited Create;
  FAlive := True;
end;

function TAtlasTrackerPathsAlive.Alive: Boolean;
begin
  Result := FAlive;
end;

procedure TAtlasTrackerPathsAlive.Release;
begin
  FAlive := False;
end;

{ TAtlasTrackerSuggestDialog }

constructor TAtlasTrackerSuggestDialog.CreateDialog(AOwner: TComponent; const ATitle: string);
begin
  inherited CreateDialog(AOwner, TAtlasNewIssueStrings.Fmt(TAtlasNewIssueTextId.SuggestTitle, [ATitle]),
    cDialogWidth);

  FIntro := TAtlasWrapLabel.Create(Self);
  FIntro.Parent := Self;
  FIntro.Top := NextTop;
  FIntro.Align := alTop;
  FIntro.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FIntro, cGap, cGap, cGap, 0);
  FIntro.Caption := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.SuggestIntro);

  FList := TAtlasListView.Create(Self);
  // Klick auf den Spaltenkopf sortiert (#3878); das Ergebnis bleibt in der Reihenfolge der Vorschläge.
  TAtlasListView.MakeSortable(FList);
  FList.Parent := Self;
  FList.Top := NextTop;
  FList.Height := ScaleValue(cListHeight);
  FList.Align := alTop;
  FList.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FList, cGap, cGap, cGap, 0);
  FList.ViewStyle := vsReport;
  FList.Checkboxes := True;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  AddColumn(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.SuggestColumnPath), cPathWidth);
  AddColumn(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.SuggestColumnKind), cKindWidth);
  AddColumn(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.SuggestColumnWhy), cWhyWidth);

  FNote := TLabel.Create(Self);
  FNote.Parent := Self;
  FNote.Top := NextTop;
  FNote.Align := alTop;
  FNote.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FNote, cGap, cGap div 2, cGap, 0);
  FNote.Caption := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.SuggestSearching);

  AddButtons;
  // Größer ziehen: Die Liste nimmt die Höhe auf.
  AllowResize(FList);
end;

procedure TAtlasTrackerSuggestDialog.AddButtons;
var
  mButtons: TAtlasButtonRow;
begin
  mButtons := AddButtonRow;
  FBrowse := mButtons.AddButton(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.SuggestNothing));
  FBrowse.ModalResult := cBrowseResult;
  FBrowse.Visible := False;
  FApply := mButtons.AddButton(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.SuggestApply),
    TAtlasButtonKind.Default);
  FApply.ModalResult := mrOk;
  FApply.Enabled := False;
  FCancel := mButtons.AddButton(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueDialogCancel),
    TAtlasButtonKind.Cancel);
  FitHeight;
end;

procedure TAtlasTrackerSuggestDialog.AddColumn(const ACaption: string; AWidth: Integer);
var
  mColumn: TListColumn;
begin
  mColumn := FList.Columns.Add;
  mColumn.Caption := ACaption;
  mColumn.Width := ScaleValue(AWidth);
end;

procedure TAtlasTrackerSuggestDialog.Fill(const AItems: TArray<TAtlasTrackerPathSuggestion>);
var
  mItem: TAtlasTrackerPathSuggestion;
  mRow: TListItem;
begin
  FItems := Copy(AItems);
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mItem in FItems do
    begin
      mRow := FList.Items.Add;
      mRow.Caption := mItem.Folder;
      mRow.SubItems.Add(mItem.Kind);
      mRow.SubItems.Add(WhyText(mItem));
      mRow.Checked := mItem.Checked;
    end;
  finally
    FList.Items.EndUpdate;
  end;
  TAtlasListView.ResortList(FList);
  FNote.Caption := '';
  FBrowse.Visible := Length(FItems) = 0;
  FApply.Enabled := Length(FItems) > 0;
end;

function TAtlasTrackerSuggestDialog.CheckedFolders: TArray<string>;
var
  mIndex: Integer;
  mItem: TListItem;
begin
  Result := nil;
  for mIndex := 0 to FList.Items.Count - 1 do
  begin
    mItem := TAtlasListRows.FindRow(FList, mIndex);
    if (mItem <> nil) and mItem.Checked then
    begin
      Result := Result + [mItem.Caption];
    end;
  end;
end;

class function TAtlasTrackerSuggestDialog.WhyText(const AItem: TAtlasTrackerPathSuggestion): string;
const
  cIds: array[TAtlasTrackerPathReason] of TAtlasNewIssueTextId = (TAtlasNewIssueTextId.SuggestWhyProject,
    TAtlasNewIssueTextId.SuggestWhyExternal, TAtlasNewIssueTextId.SuggestWhySubmodule,
    TAtlasNewIssueTextId.SuggestWhyGroup, TAtlasNewIssueTextId.SuggestWhyRemote,
    TAtlasNewIssueTextId.SuggestWhyWorktree);
begin
  Result := TAtlasNewIssueStrings.Fmt(cIds[AItem.Reason], [AItem.Detail]);
end;

class function TAtlasTrackerSuggestDialog.Execute(const ATitle: string; const AStart: TAtlasTrackerSuggestStart;
  out APaths: TArray<string>): TAtlasTrackerSuggestAnswer;
var
  mDialog: TAtlasTrackerSuggestDialog;
  mAlive: IAtlasTrackerPathsAlive;
  mModal: Integer;
begin
  APaths := nil;
  mAlive := TAtlasTrackerPathsAlive.Create;
  mDialog := TAtlasTrackerSuggestDialog.CreateDialog(nil, ATitle);
  try
    if Assigned(AStart) then
    begin
      AStart(
        procedure(AItems: TArray<TAtlasTrackerPathSuggestion>)
        begin
          // Dialog schon zu: Das Ergebnis gilt nicht mehr.
          if mAlive.Alive then
          begin
            mDialog.Fill(AItems);
          end;
        end);
    end;
    mModal := mDialog.ShowModal;
    APaths := mDialog.CheckedFolders;
    Result := TAtlasTrackerSuggestAnswer.Cancel;
    if mModal = cBrowseResult then
    begin
      Result := TAtlasTrackerSuggestAnswer.Browse;
    end
    else if (mModal = mrOk) and (Length(APaths) > 0) then
    begin
      Result := TAtlasTrackerSuggestAnswer.Apply;
    end;
  finally
    mAlive.Release;
    mDialog.Free;
  end;
end;

end.
