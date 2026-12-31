/// <summary>Reiter „Einfügen“ und „Projektdatei“ (.atlas).</summary>
/// <remarks>
/// Reiter „Einfügen“ (Hinweis auf Vorlagen der Projektdatei, #486) und „Projektdatei“ (.atlas).</remarks>
unit Atlas.IDE.Base.Settings.Hosting.Page.TeamFile;

interface

uses
  System.SysUtils,
  Vcl.StdCtrls,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Base.Settings.Hosting.Page.Host;

type
  /// <summary>Reiter „Einfügen“ (Hinweis auf Vorlagen der Projektdatei, #486) und „Projektdatei“ (.atlas).</summary>
  TAtlasSettingsTeamFilePart = class(TAtlasSettingsPagePart)
  private
    // Projektdatei .atlas (#486): Schalter, Anzeige der Werte „aus .atlas“, Öffnen; Hinweis bei den Vorlagen.
    FTeamFile: TCheckBox;
    FTeamFileInfo: TLabel;
    FTeamFileOpen: TButton;
    FTeamSnippets: TLabel;
    FOnTeamFile: TFunc<TAtlasTeamSettings>;
    FOnOpenTeamFile: TProc;
    /// <summary>Baut den Abschnitt der Projektdatei mit Schalter, Erklärung und Knopf zum Öffnen.</summary>
    procedure AddTeamFileSection;
    /// <summary>Schalter der Projektdatei geklickt: Stand auffrischen.</summary>
    procedure TeamFileClick(Sender: TObject);
    /// <summary>Knopf: öffnet die Projektdatei und frischt den Stand auf.</summary>
    procedure TeamFileOpenClick(Sender: TObject);
    /// <summary>Schreibzugriff auf die Abfrage der Projektdatei; frischt den Stand auf.</summary>
    procedure SetOnTeamFile(const AValue: TFunc<TAtlasTeamSettings>);
  public
    /// <summary>Baut den Reiter „Einfügen“.</summary>
    procedure Build;
    /// <summary>Baut den Reiter „Projektdatei“.</summary>
    procedure Build2;
    procedure Load(const ASettings: TAtlasPluginSettings); override;
    /// <summary>Anzeige der Projektdatei neu aufbauen (#486).</summary>
    procedure RefreshTeamFile;
    /// <summary>Projektdatei .atlas des aktiven Projekts (#486) für die Anzeige „aus .atlas“; nil = keine.</summary>
    property OnTeamFile: TFunc<TAtlasTeamSettings> read FOnTeamFile write SetOnTeamFile;
    /// <summary>„Projektdatei öffnen“: anlegen, falls es sie nicht gibt, und im Editor öffnen (#486).</summary>
    property OnOpenTeamFile: TProc read FOnOpenTeamFile write FOnOpenTeamFile;
    /// <summary>Schalter der Projektdatei (#486, für Tests).</summary>
    [TestSeam]
    property TeamFileCheck: TCheckBox read FTeamFile;
    /// <summary>Stand der Projektdatei (für Tests).</summary>
    [TestSeam]
    property TeamFileInfo: TLabel read FTeamFileInfo;
    /// <summary>Knopf zum Öffnen der Projektdatei (für Tests).</summary>
    [TestSeam]
    property TeamFileOpenButton: TButton read FTeamFileOpen;
    /// <summary>Hinweis auf die Vorlagen der Projektdatei (für Tests).</summary>
    [TestSeam]
    property TeamSnippetsLabel: TLabel read FTeamSnippets;
  end;

implementation

uses
  Vcl.Controls,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.IDE.Base.Settings.Hosting.Page.Sheets;

const
  // Höhe des Hinweises zur Teamdatei.
  cTeamFileHintHeight = 36;
  /// <summary>Breite des Knopfs „Projektdatei öffnen“ (längere Beschriftung als die übrigen Knöpfe).</summary>
  cTeamFileOpenWidth = 180;
  /// <summary>Höhe der Werte aus der Projektdatei (bis etwa zehn Zeilen).</summary>
  cTeamFileInfoHeight = 180;
  /// <summary>Höhe der Zeile mit den Vorlagen aus der Projektdatei.</summary>
  cTeamSnippetsHeight = 20;

/// <summary>Fehler einer ungültigen Projektdatei; mit Zeile und Spalte, wenn bekannt: Dort steht er im JSON.
/// </summary>
function TeamInvalidText(const ATeam: TAtlasTeamSettings): string;
var
  mIssue: TAtlasTeamIssue;
begin
  Result := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTeamFileInvalid);
  for mIssue in ATeam.Issues do
  begin
    if (mIssue.Kind = TAtlasTeamIssueKind.Syntax) and (mIssue.Line > 0) then
    begin
      Exit(TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsTeamFileInvalidAt, [mIssue.Line, mIssue.Column]));
    end;
  end;
end;

/// <summary>Werte einer gültigen Projektdatei nach der Zeile mit ihrem Ort.</summary>
function TeamValueLines(const ATeam: TAtlasTeamSettings): TArray<string>;
var
  mValue: TAtlasTeamValue;
begin
  Result := nil;
  for mValue in TAtlasTeamFile.Values(ATeam) do
  begin
    Result := Result + [TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsTeamFileValue, [mValue.Key,
      mValue.Value])];
  end;
  if Length(Result) = 0 then
  begin
    Result := Result + [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTeamFileNoValues)];
  end;
  if Length(ATeam.Issues) > 0 then
  begin
    Result := Result + [TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsTeamFileIssues, [Length(ATeam.Issues)])];
  end;
end;

/// <summary>Zeilen der Anzeige „aus .atlas“ (#486).</summary>
function TeamFileLines(AOn: Boolean; const ATeam: TAtlasTeamSettings): TArray<string>;
begin
  if not AOn then
  begin
    Result := TArray<string>.Create(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTeamFileOff));
  end
  else if ATeam.Project = '' then
  begin
    Result := TArray<string>.Create(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTeamFileNoProject));
  end
  else if not ATeam.Exists then
  begin
    Result := TArray<string>.Create(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTeamFileMissing));
  end
  else if not ATeam.Valid then
  begin
    Result := TArray<string>.Create(TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsTeamFileLocation,
      [ATeam.FileName]),
      TeamInvalidText(ATeam));
  end
  else
  begin
    Result := TArray<string>.Create(TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsTeamFileLocation,
      [ATeam.FileName])) +
      TeamValueLines(ATeam);
  end;
end;

{ TAtlasSettingsTeamFilePart }

procedure TAtlasSettingsTeamFilePart.SetOnTeamFile(const AValue: TFunc<TAtlasTeamSettings>);
begin
  FOnTeamFile := AValue;
  RefreshTeamFile;
end;

procedure TAtlasSettingsTeamFilePart.Load(const ASettings: TAtlasPluginSettings);
begin
  RefreshTeamFile;
end;

procedure TAtlasSettingsTeamFilePart.AddTeamFileSection;
var
  mPanel: TWinControl;
begin
  // Projektdatei .atlas (#486): Schalter, Erklärung, „Projektdatei öffnen“ und jeder Wert mit „aus .atlas“.
  FTeamFile := BindCheck('TeamFile', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTeamFile)));
  FTeamFile.OnClick := TeamFileClick;
  Attach(AddWrappedLabel(cTeamFileHintHeight,
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTeamFileHint)).Parent, FTeamFile);
  mPanel := AddPanel(cButtonRowHeight);
  FTeamFileOpen := AddColumnButton(mPanel, 0, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTeamFileOpen),
    TeamFileOpenClick);
  FTeamFileOpen.Width := FTeamFileOpen.ScaleValue(cTeamFileOpenWidth);
  Attach(mPanel, FTeamFile);
  FTeamFileInfo := AddWrappedLabel(cTeamFileInfoHeight, '');
  Attach(FTeamFileInfo.Parent, FTeamFile);
  RefreshTeamFile;
end;

procedure TAtlasSettingsTeamFilePart.TeamFileClick(Sender: TObject);
begin
  RefreshTeamFile;
end;

procedure TAtlasSettingsTeamFilePart.TeamFileOpenClick(Sender: TObject);
begin
  if Assigned(FOnOpenTeamFile) then
  begin
    FOnOpenTeamFile();
  end;
  RefreshTeamFile;
end;

procedure TAtlasSettingsTeamFilePart.Build;
begin
  // Was beim Übernehmen eingefügt wird.
  AddSheet(TAtlasSettingsTextId.SettingsTabInsert);
  BindCheck('AutoParentheses', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsParentheses)));
  BindCheck('FixCase', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsFixCase)));
  BindCheck('CommitCharacters', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsCommitChars)));
  BindCheck('AutoUses', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsAutoUses)));
  BindCheck('ParameterHints', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsParameterHints)));
  BindCheck('FormatPlaceholders',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsFormatPlaceholders)));
  // Code-Vorlagen (#51).
  BindCheck('Snippets', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsSnippets)));
  BindCheck('ImportIdeTemplates',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportIdeTemplates)));
  // Vorlagen aus der Projektdatei (#486); leer ohne .atlas.
  FTeamSnippets := AddWrappedLabel(cTeamSnippetsHeight, '');
end;

procedure TAtlasSettingsTeamFilePart.Build2;
begin
  AddSheet(TAtlasSettingsTextId.SettingsTabTeamFile);
  AddTeamFileSection;
end;

procedure TAtlasSettingsTeamFilePart.RefreshTeamFile;
var
  mTeam: TAtlasTeamSettings;
begin
  // Ausgeschaltet wird die Datei nicht gelesen.
  mTeam := TAtlasTeamFile.Empty;
  if FTeamFile.Checked and Assigned(FOnTeamFile) then
  begin
    mTeam := FOnTeamFile();
  end;
  FTeamSnippets.Caption := '';
  if mTeam.Valid and (mTeam.Snippets <> '') then
  begin
    FTeamSnippets.Caption := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsTeamSnippets, [mTeam.Snippets]);
  end;
  FTeamFileInfo.Caption := string.Join(sLineBreak, TeamFileLines(FTeamFile.Checked, mTeam));
  Allow(FTeamFileOpen, FTeamFile.Checked and (mTeam.Project <> ''));
end;

end.
