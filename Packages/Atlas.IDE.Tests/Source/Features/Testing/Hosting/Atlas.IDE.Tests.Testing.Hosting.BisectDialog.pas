/// <summary>Fenster „Verursacher suchen“: gefundene Verursacher mit Sprung zum Test und Debuggen beider
/// Tests.</summary>
/// <remarks>
/// Fenster „Verursacher suchen“ (#2400), ohne Open Tools API:
///   X wird rot, wenn diese 2 Tests vorher laufen:
///   Test
///   Demo.Tests.TSettingsTests.SaveRestores
///   11 Läufe in 3:40 min.
///   [Zum Verursacher] [Beide Tests im Debugger] [Schließen]
/// Die Wahl gibt das Fenster zurück (mit dem Index des gewählten Verursachers); springen und debuggen macht der
/// Aufrufer, nachdem das Fenster zu ist.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.BisectDialog;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Text.TestSeam,
  Atlas.IDE.Tests.Testing.Contract.Bisect,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasTestsBisectDialog = class(TAtlasDialog)
  public const
    cDialogWidth = 640;
    cListHeight = 140;
    cNoteHeight = 24;
    cTestWidth = 600;
  private
    FCulprits: TArray<string>;
    FList: TAtlasListView;
    FJump: TButton;
    FDebug: TButton;
    FClose: TButton;
    /// <summary>Namen der Verursacher in die Liste schreiben.</summary>
    procedure Fill;
  protected
    procedure DoShow; override;
  public
    /// <summary>Fenster für das Ergebnis AInfo anlegen: Zusammenfassung, Liste der Verursacher und Knöpfe.</summary>
    constructor CreateDialog(AOwner: TComponent; const AInfo: TAtlasBisectInfo);
    /// <summary>Index des gewählten Verursachers; 0 ohne Wahl.</summary>
    function ChosenIndex: Integer;
    /// <summary>Modal zeigen; ACulprit ist der Index des gewählten Verursachers.</summary>
    class function Execute(const AInfo: TAtlasBisectInfo; out ACulprit: Integer): TAtlasBisectChoice; static;
    /// <summary>Wahl zum ModalResult des Fensters.</summary>
    class function ChoiceOf(AModalResult: TModalResult): TAtlasBisectChoice; static;
    /// <summary>Liste der Verursacher (für Tests).</summary>
    [TestSeam]
    property List: TAtlasListView read FList;
    /// <summary>Knopf „Zum Verursacher“ (für Tests).</summary>
    [TestSeam]
    property JumpButton: TButton read FJump;
    /// <summary>Knopf „Beide Tests im Debugger“ (für Tests).</summary>
    [TestSeam]
    property DebugButton: TButton read FDebug;
  end;

implementation

uses
  System.UITypes,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Tests.Testing.Hosting.Texts;

{ TAtlasTestsBisectDialog }

constructor TAtlasTestsBisectDialog.CreateDialog(AOwner: TComponent; const AInfo: TAtlasBisectInfo);
var
  mRow: TPanel;
  mButtons: TAtlasButtonRow;
begin
  inherited CreateDialog(AOwner, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.BisectTitle), cDialogWidth);
  FCulprits := AInfo.Culprits;
  AddNote(cNoteHeight).ShowNote(AInfo.Summary, TAtlasSignalKind.Info);
  mRow := AddRow(cListHeight);
  FList := TAtlasListView.Create(Self);
  FList.Parent := mRow;
  FList.Align := alClient;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsSlowestTest), cTestWidth);
  FList.FillColumn(0, cTestWidth);
  AddNote(cNoteHeight).ShowNote(AInfo.Stats, TAtlasSignalKind.Info);
  mButtons := AddButtonRow;
  FJump := mButtons.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.BisectJump));
  FJump.ModalResult := mrYes;
  FDebug := mButtons.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.BisectDebug));
  FDebug.ModalResult := mrRetry;
  FClose := mButtons.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsCompareClose),
    TAtlasButtonKind.Cancel);
  ActiveControl := FJump;
  FitHeight;
  AllowResize(mRow);
end;

procedure TAtlasTestsBisectDialog.DoShow;
begin
  inherited;
  // Die Liste hat erst jetzt ein Fenster.
  if FList.Items.Count = 0 then
  begin
    Fill;
  end;
end;

procedure TAtlasTestsBisectDialog.Fill;
var
  mName: string;
begin
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mName in FCulprits do
    begin
      FList.Items.Add.Caption := mName;
    end;
  finally
    FList.Items.EndUpdate;
  end;
  if FList.Items.Count > 0 then
  begin
    FList.Items[0].Selected := True;
    FList.Items[0].Focused := True;
  end;
  FList.FitColumns;
end;

function TAtlasTestsBisectDialog.ChosenIndex: Integer;
begin
  Result := 0;
  if FList.Selected <> nil then
  begin
    Result := FList.Selected.Index;
  end;
end;

class function TAtlasTestsBisectDialog.Execute(const AInfo: TAtlasBisectInfo;
  out ACulprit: Integer): TAtlasBisectChoice;
var
  mDialog: TAtlasTestsBisectDialog;
begin
  mDialog := TAtlasTestsBisectDialog.CreateDialog(nil, AInfo);
  try
    Result := ChoiceOf(mDialog.ShowModal);
    ACulprit := mDialog.ChosenIndex;
  finally
    mDialog.Free;
  end;
end;

class function TAtlasTestsBisectDialog.ChoiceOf(AModalResult: TModalResult): TAtlasBisectChoice;
begin
  case AModalResult of
    mrYes:
      Result := TAtlasBisectChoice.GoToCulprit;
    mrRetry:
      Result := TAtlasBisectChoice.DebugBoth;
  else
    Result := TAtlasBisectChoice.Close;
  end;
end;

end.
