/// <summary>Dialog „Logdateien mitlesen“: Pfade des Startprofils eintragen, mit Prüfung der Makros.</summary>
/// <remarks>
/// Dialog „Logdateien mitlesen“ (#4002), reine VCL: ein Pfad je Zeile, „Datei wählen …“ hängt eine Datei an (relativ,
/// wenn sie unter dem Ordner des Projekts liegt). Unter dem Feld steht, ab welchem Ordner relative Pfade gelten, oder
/// das erste unbekannte Makro. Ein Profil aus der .atlas ist nur lesbar. Aufgebaut im Code (keine DFM).</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LogFilesDialog;

interface

uses
  System.Classes,
  Vcl.StdCtrls,
  Atlas.Plugin.Projects.PathMacros,
  Atlas.Plugin.StartProfiles.LogFiles,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Dialog „Logdateien mitlesen“: Dateien des Startprofils bzw. Projekts, eine je Zeile.</summary>
  TAtlasLogFilesDialog = class(TAtlasDialog)
  private
    /// <summary>Dateien und ihre Herkunft (Startprofil oder Projekt).</summary>
    FList: TAtlasStartLogFileList;
    /// <summary>Löst Makros wie $(OUTPUTDIR) auf.</summary>
    FVariable: TAtlasPathVariable;
    /// <summary>Eingabe, eine Datei je Zeile.</summary>
    FFiles: TMemo;
    /// <summary>Hinweis zu den Pfaden bzw. auf ein unbekanntes Makro.</summary>
    FNote: TAtlasNoteLabel;
    /// <summary>Überschrift: das Profil, zu dem die Liste gehört.</summary>
    function HeadText: string;
    /// <summary>Legt das Eingabefeld und den Hinweis darunter an.</summary>
    procedure CreateFiles;
    /// <summary>Legt die Knöpfe an; bei einem Profil aus der .atlas nur „Abbrechen“.</summary>
    procedure CreateButtons;
    /// <summary>Eingabe geändert: zeigt das erste unbekannte Makro oder den Hinweis zu den Pfaden.</summary>
    procedure FilesChange(Sender: TObject);
    /// <summary>Hängt eine ausgewählte Datei an.</summary>
    procedure ChooseClick(Sender: TObject);
  public
    /// <summary>Dialog zur Liste AList; AVariable liefert die Werte der Makros (nil = keine).</summary>
    constructor CreateFor(AOwner: TComponent; const AList: TAtlasStartLogFileList;
      const AVariable: TAtlasPathVariable);
    /// <summary>Eingetragene Dateien.</summary>
    function Files: TArray<string>;
    /// <summary>Zeigt den Dialog; True mit den Dateien in AFiles nach „Speichern“.</summary>
    class function Execute(const AList: TAtlasStartLogFileList; const AVariable: TAtlasPathVariable;
      out AFiles: TArray<string>): Boolean; static;
    /// <summary>Eingabefeld, ein Pfad je Zeile.</summary>
    property FilesMemo: TMemo read FFiles;
    /// <summary>Hinweis unter dem Eingabefeld.</summary>
    property Note: TAtlasNoteLabel read FNote;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.Controls,
  Vcl.Dialogs,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogTexts;

const
  // Maße in logischen Pixeln (96 dpi).
  /// <summary>Breite des Dialogs.</summary>
  cWidth = 560;
  /// <summary>Zeile über dem Feld: wofür die Liste gilt.</summary>
  cHeadHeight = 22;
  /// <summary>Feld mit einem Pfad je Zeile.</summary>
  cFilesHeight = 110;
  /// <summary>Hinweis unter dem Feld.</summary>
  cNoteHeight = 36;

{ TAtlasLogFilesDialog }

constructor TAtlasLogFilesDialog.CreateFor(AOwner: TComponent; const AList: TAtlasStartLogFileList;
  const AVariable: TAtlasPathVariable);
begin
  inherited CreateDialog(AOwner, TAtlasEventLogStrings.Text(TAtlasEventLogTextId.LogFilesTitle), cWidth);
  FList := AList;
  FVariable := AVariable;
  AddLabel(AddRow(cHeadHeight), HeadText).ShowAccelChar := False;
  CreateFiles;
  CreateButtons;
  FitHeight;
  ActiveControl := FFiles;
  FilesChange(nil);
end;

function TAtlasLogFilesDialog.HeadText: string;
begin
  if FList.Profile = '' then
  begin
    Result := TAtlasEventLogStrings.Text(TAtlasEventLogTextId.LogFilesNoProfile);
  end
  else
  begin
    Result := TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.LogFilesProfile, [FList.Profile]);
  end;
end;

procedure TAtlasLogFilesDialog.CreateFiles;
begin
  FFiles := TMemo.Create(Self);
  FFiles.Parent := AddRow(cFilesHeight);
  FFiles.Align := alClient;
  FFiles.ScrollBars := ssVertical;
  FFiles.WordWrap := False;
  FFiles.WantTabs := False;
  FFiles.Text := string.Join(sLineBreak, FList.Files);
  FFiles.ReadOnly := FList.Team;
  FFiles.OnChange := FilesChange;
  AcceptOnCtrlEnter(FFiles,
    procedure
    begin
      if not FList.Team then
      begin
        ModalResult := mrOk;
      end;
    end);
  FNote := AddNote(cNoteHeight);
end;

procedure TAtlasLogFilesDialog.CreateButtons;
var
  mButtons: TAtlasButtonRow;
  mButton: TButton;
begin
  mButtons := AddButtonRow;
  if not FList.Team then
  begin
    mButton := mButtons.AddButton(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.LogFilesSave),
      TAtlasButtonKind.Default);
    mButton.ModalResult := mrOk;
    mButton := mButtons.AddButton(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.LogFilesChoose));
    mButton.OnClick := ChooseClick;
  end;
  mButtons.AddButton(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.LogFilesCancel), TAtlasButtonKind.Cancel);
end;

function TAtlasLogFilesDialog.Files: TArray<string>;
begin
  Result := TAtlasStartLogFiles.Parse(FFiles.Text);
end;

procedure TAtlasLogFilesDialog.FilesChange(Sender: TObject);
var
  mList: TAtlasStartLogFileList;
  mFile: TAtlasStartLogFile;
begin
  if FList.Team then
  begin
    FNote.ShowNote(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.LogFilesTeam), TAtlasSignalKind.Info);
    Exit;
  end;
  mList := FList;
  mList.Files := Files;
  for mFile in TAtlasStartLogFiles.Resolve(mList, FVariable) do
  begin
    if mFile.UnknownMacro <> '' then
    begin
      FNote.ShowNote(TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.LogFilesUnknownMacro, [mFile.UnknownMacro]),
        TAtlasSignalKind.Warn);
      Exit;
    end;
  end;
  FNote.ShowNote(TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.LogFilesHint, [FList.BaseFolder]),
    TAtlasSignalKind.Info);
end;

procedure TAtlasLogFilesDialog.ChooseClick(Sender: TObject);
var
  mDialog: TOpenDialog;
begin
  mDialog := TOpenDialog.Create(nil);
  try
    mDialog.Filter := TAtlasEventLogStrings.Text(TAtlasEventLogTextId.LogFilesFileTypes);
    mDialog.InitialDir := FList.BaseFolder;
    if mDialog.Execute(Handle) then
    begin
      FFiles.Text := string.Join(sLineBreak,
        TAtlasStartLogFiles.Parse(FFiles.Text + sLineBreak +
        TAtlasStartLogFiles.EntryFor(FList.BaseFolder, mDialog.FileName)));
    end;
  finally
    mDialog.Free;
  end;
end;

class function TAtlasLogFilesDialog.Execute(const AList: TAtlasStartLogFileList;
  const AVariable: TAtlasPathVariable; out AFiles: TArray<string>): Boolean;
var
  mDialog: TAtlasLogFilesDialog;
begin
  AFiles := nil;
  mDialog := TAtlasLogFilesDialog.CreateFor(nil, AList, AVariable);
  try
    Result := (mDialog.ShowModal = mrOk) and not AList.Team;
    if Result then
    begin
      AFiles := mDialog.Files;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
