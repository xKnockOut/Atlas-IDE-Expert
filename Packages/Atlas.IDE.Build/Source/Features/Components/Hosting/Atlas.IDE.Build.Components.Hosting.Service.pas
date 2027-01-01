/// <summary>Fenster „Atlas Components“ in der IDE: zeigt das Fenster und liest die Stückliste des aktiven Projekts vom
/// Server.</summary>
/// <remarks>
/// Fenster „Atlas Components“ (#3618) in der IDE:
/// - Execute zeigt das Fenster (Befehl der Palette und Eintrag im Untermenü „Build“) und liest die Stückliste des
///   aktiven Projekts über atlas.server.sbomComponents im Hintergrund; die Antwort füllt die Liste (SetData). Ermittelt
///   der Server noch ("pending"), zeigt das Fenster „wird ermittelt …“ und fragt nach cPollMs wieder; bleibt die
///   Antwort aus, nennt es die Zeitüberschreitung statt eines Lesefehlers.
/// - „Aktualisieren“ liest neu; eine Antwort nach dem Abmelden oder einer neueren Anfrage fällt weg.
/// - „Stückliste speichern …“ lässt den Server über atlas.server.sbom schreiben und meldet die Datei im
///   Meldungsfenster.
/// - „CSV exportieren …“ (Knopf, Kontextmenü, Strg+E; #3886) fragt nach der Datei (Vorschlag
///   „&lt;Projekt&gt;-komponenten.csv“ neben dem Projekt) und schreibt die gezeigten Zeilen in der Reihenfolge der
///   Liste (Atlas.IDE.Build.Components.Hosting.Csv) mit dem Trenner aus build.componentsCsvSeparator bzw. dem
///   Listentrennzeichen des Systems. Die Statuszeile nennt danach Datei und Zeilenzahl; ein Schreibfehler steht dort
///   und im Meldungsfenster.
/// - „Angaben ergänzen …“ zeigt den Dialog (Atlas.IDE.Build.Components.Hosting.Dialog); beim Speichern prüft der Server
///   die Lizenz und liefert den neuen Text der atlas.json (atlas.server.sbomDetails), die IDE-Schicht schreibt ihn
///   in dieselbe Datei (Projekt oder globale Datei); danach liest das Fenster neu. Lässt sich die Datei nicht lesen,
///   bricht das Speichern mit einem Hinweis ab, statt sie mit nur der neuen Angabe zu ersetzen.
/// - Dienste (Antworten und Filter, Befehl im Hintergrund, Projekt, Dateien, Ordner öffnen, Meldungen) reicht die
///   Shell als TAtlasComponentsServices herein und gibt den Dienst beim Abmelden frei (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Components.Hosting.Service;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Build.Components.Hosting.Frame,
  Atlas.IDE.Build.Components.Contract;

type
  /// <summary>Fenster „Atlas Components“: Execute zeigt es und liest die Stückliste.</summary>
  IAtlasComponentsService = interface(IAtlasDialogCommand)
    ['{4D9C12F7-A35B-4E60-8C71-E20B6F58D94A}']
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    procedure ThemeChanged;
    /// <summary>Hat das Fenster in dieser Sitzung schon einmal neben der Projektverwaltung angedockt?</summary>
    function Placed: Boolean;
  end;

  /// <summary>Umsetzung; besitzt das andockbare Fenster.</summary>
  TAtlasComponentsService = class(TAtlasDialogFlow, IAtlasComponentsService)
  private
    FServices: TAtlasComponentsServices;
    /// <summary>Andockbares Fenster; nil nach dem Abmelden.</summary>
    FDock: TAtlasFrameDock;
    /// <summary>Hat das Fenster in dieser Sitzung schon einmal neben der Projektverwaltung angedockt?</summary>
    FPlaced: Boolean;
    /// <summary>Nachfrage, solange der Server ermittelt.</summary>
    FPoll: TTimer;
    /// <summary>Start der laufenden Anfrage (TThread.GetTickCount64).</summary>
    FStarted: UInt64;
    /// <summary>Nachfrage, solange der Server die Stückliste zum Speichern bildet.</summary>
    FSavePoll: TTimer;
    /// <summary>Fragt die Stückliste noch einmal ab.</summary>
    procedure PollTimer(Sender: TObject);
    /// <summary>Fragt die gespeicherte Stückliste noch einmal ab.</summary>
    procedure SavePollTimer(Sender: TObject);
    /// <summary>Inhalt des Fensters; nil, solange es keinen gibt.</summary>
    function Frame: TAtlasComponentsFrame;
    /// <summary>Neuer Inhalt AFrame: verdrahten und füllen.</summary>
    procedure FrameMade(AFrame: TCustomFrame);
    /// <summary>Datei des aktiven Projekts; '' ohne.</summary>
    function ProjectFile: string;
    /// <summary>Verbindet den Inhalt AFrame mit den Befehlen.</summary>
    procedure Wire(AFrame: TAtlasComponentsFrame);
    /// <summary>Liest die Stückliste des aktiven Projekts neu, wenn das Fenster Inhalt hat.</summary>
    procedure Refresh;
    /// <summary>Zeigt die Antwort auf die jüngste Anfrage oder fragt später nach.</summary>
    procedure ComponentsArrived(const AAnswer: string);
    /// <summary>Meldet die gespeicherte Stückliste oder fragt später nach.</summary>
    procedure SbomArrived(const AAnswer: string);
    /// <summary>„Aktualisieren“.</summary>
    procedure RefreshClick(Sender: TObject);
    /// <summary>„Stückliste speichern …“.</summary>
    procedure SaveClick(Sender: TObject);
    /// <summary>„CSV exportieren …“.</summary>
    procedure ExportCsvClick(Sender: TObject);
    /// <summary>Schreibt die Zeilen ARows in die CSV-Datei AFileName und meldet das Ergebnis.</summary>
    procedure WriteCsv(const ARows: TAtlasComponentRows; const AFileName: string);
    /// <summary>„Angaben ergänzen …“ zur gewählten Zeile.</summary>
    procedure CompleteClick(Sender: TObject);
    /// <summary>Öffnet den Ordner der gewählten Zeile.</summary>
    procedure OpenFolderClick(Sender: TObject);
    /// <summary>Lässt den Server die Angaben ADetails prüfen und schreibt sie; ADone bekommt das Ergebnis.</summary>
    procedure SaveDetails(const ADetails: TAtlasComponentDetails; const ADone: TAtlasComponentsSaveDone);
    /// <summary>Schreibt den neuen Text aus AAnswer in AFileName, die Datei, deren Text der Server bekommen
    /// hat.</summary>
    procedure DetailsArrived(const AFileName, AAnswer: string; const ADone: TAtlasComponentsSaveDone);
    /// <summary>Zeigt den modalen Dialog „Angaben ergänzen“ zur Zeile ARow.</summary>
    procedure ShowDetailsDialog(const ARow: TAtlasComponentRow);
  protected
    /// <inheritdoc/>
    procedure Forget; override;
  public
    /// <summary>Dienst mit den Diensten AServices der Shell; APlaced: Das Fenster hat in dieser Sitzung schon einmal
    /// neben der Projektverwaltung angedockt.</summary>
    constructor Create(const AServices: TAtlasComponentsServices; APlaced: Boolean);
    /// <inheritdoc/>
    procedure Execute;
    /// <inheritdoc/>
    procedure ThemeChanged;
    /// <inheritdoc/>
    function Placed: Boolean;
  end;

implementation

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Dialogs,
  Atlas.IDE.Build.Components.Hosting.View,
  Atlas.IDE.Build.Components.Hosting.Csv,
  Atlas.IDE.Build.Components.Hosting.Dialog,
  Atlas.IDE.Build.Components.Hosting.Texts;

const
  /// <summary>Kennung, unter der der Desktop die Lage des Fensters merkt.</summary>
  cWindowId = 'AtlasComponents';
  /// <summary>Lesen der Stückliste braucht den Index des Projekts; die Grenze gilt nur einer hängenden Verbindung.
  /// </summary>
  cComponentsTimeoutMs = 120000;
  cDetailsTimeoutMs = 30000;
  cSbomTimeoutMs = 120000;

/// <summary>Fehlschlag ohne Feld und ohne Vorschlag.</summary>
function Fail(const AMessage: string): TAtlasComponentsSaveOutcome;
begin
  Result := TAtlasComponentsSaveOutcome.Failure('', AMessage, '');
end;

/// <summary>Titel des Fensters in der jetzigen Sprache.</summary>
function WindowCaption: string;
begin
  Result := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Caption);
end;

{ TAtlasComponentsService }

constructor TAtlasComponentsService.Create(const AServices: TAtlasComponentsServices; APlaced: Boolean);
begin
  inherited Create;
  FServices := AServices;
  if not Assigned(FServices.Message) then
  begin
    // Ohne Meldungsansicht bleiben Meldungen still.
    FServices.Message :=
      procedure(AText: string)
      begin
      end;
  end;
  FPlaced := APlaced;
  FPoll := TTimer.Create(nil);
  FPoll.Enabled := False;
  FPoll.Interval := TAtlasComponentsView.cPollMs;
  FPoll.OnTimer := PollTimer;
  FSavePoll := TTimer.Create(nil);
  FSavePoll.Enabled := False;
  FSavePoll.Interval := TAtlasComponentsView.cPollMs;
  FSavePoll.OnTimer := SavePollTimer;
  // Früh anmelden, damit der Desktop das Fenster speichert und wiederherstellt (#879).
  FDock := TAtlasFrameDock.Create(cWindowId, WindowCaption, TAtlasComponentsFrame, FrameMade);
end;

procedure TAtlasComponentsService.Forget;
var
  mFrame: TAtlasComponentsFrame;
begin
  FreeAndNil(FPoll);
  FreeAndNil(FSavePoll);
  mFrame := Frame;
  if mFrame <> nil then
  begin
    mFrame.OnRefresh := nil;
    mFrame.OnSave := nil;
    mFrame.OnComplete := nil;
    mFrame.OnOpenFolder := nil;
    mFrame.OnExportCsv := nil;
  end;
  FreeAndNil(FDock);
  FServices := Default(TAtlasComponentsServices);
end;

function TAtlasComponentsService.Placed: Boolean;
begin
  Result := FPlaced;
end;

procedure TAtlasComponentsService.ThemeChanged;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

function TAtlasComponentsService.Frame: TAtlasComponentsFrame;
var
  mFrame: TCustomFrame;
begin
  Result := nil;
  if FDock = nil then
  begin
    Exit;
  end;
  mFrame := FDock.Frame;
  if mFrame is TAtlasComponentsFrame then
  begin
    Result := TAtlasComponentsFrame(mFrame);
  end;
end;

procedure TAtlasComponentsService.FrameMade(AFrame: TCustomFrame);
begin
  Wire(AFrame as TAtlasComponentsFrame);
  Refresh;
end;

function TAtlasComponentsService.ProjectFile: string;
begin
  Result := '';
  if Assigned(FServices.Project) then
  begin
    Result := FServices.Project();
  end;
end;

procedure TAtlasComponentsService.Wire(AFrame: TAtlasComponentsFrame);
begin
  AFrame.Logic := FServices.Logic;
  AFrame.OnRefresh := RefreshClick;
  AFrame.OnSave := SaveClick;
  AFrame.OnComplete := CompleteClick;
  AFrame.OnOpenFolder := OpenFolderClick;
  AFrame.OnExportCsv := ExportCsvClick;
end;

procedure TAtlasComponentsService.Execute;
var
  mFrame: TAtlasComponentsFrame;
begin
  if Closed then
  begin
    Exit;
  end;
  // Vorgabeplatz ist rechts: einmal je Sitzung als Reiter neben der Projektverwaltung, danach gilt der Desktop.
  if FDock.PresentBesideProjectManager(FPlaced) then
  begin
    FPlaced := True;
  end;
  mFrame := Frame;
  if mFrame = nil then
  begin
    Exit;
  end;
  Wire(mFrame);
  Refresh;
end;

procedure TAtlasComponentsService.PollTimer(Sender: TObject);
begin
  FPoll.Enabled := False;
  Refresh;
end;

procedure TAtlasComponentsService.SavePollTimer(Sender: TObject);
begin
  FSavePoll.Enabled := False;
  SaveClick(nil);
end;

procedure TAtlasComponentsService.Refresh;
var
  mSelf: IAtlasDialogFlow;
  mFrame: TAtlasComponentsFrame;
  mProject: string;
  mRequest: Integer;
  mStarted: Boolean;
begin
  FPoll.Enabled := False;
  mFrame := Frame;
  if mFrame = nil then
  begin
    Exit;
  end;
  mRequest := NewRequest;
  mSelf := Self;
  FStarted := TThread.GetTickCount64;
  mProject := ProjectFile;
  if mProject = '' then
  begin
    mFrame.ShowState(TAtlasComponentsState.Empty, TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Empty));
    Exit;
  end;
  mFrame.ShowState(TAtlasComponentsState.Loading, TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Loading));
  mStarted := Assigned(FServices.Run) and FServices.Run(TAtlasComponentsView.cComponentsCommand,
    FServices.Logic.ComponentsArguments(mProject, FServices.Configuration(), FServices.Platform()),
    cComponentsTimeoutMs,
    procedure(AAnswer: string)
    begin
      if mSelf.IsCurrent(mRequest) then
      begin
        ComponentsArrived(AAnswer);
      end;
    end);
  if not mStarted then
  begin
    mFrame.ShowState(TAtlasComponentsState.Failed, TAtlasComponentsStrings.Text(TAtlasComponentsTextId.NoServer));
  end;
end;

procedure TAtlasComponentsService.ComponentsArrived(const AAnswer: string);
var
  mFrame: TAtlasComponentsFrame;
  mSet: TAtlasComponentsSet;
begin
  mFrame := Frame;
  if mFrame = nil then
  begin
    Exit;
  end;
  if FServices.Logic.IsPending(AAnswer) then
  begin
    // Der Server ermittelt noch im Hintergrund: später nachfragen.
    mFrame.ShowState(TAtlasComponentsState.Loading, TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Loading));
    FPoll.Enabled := True;
  end
  else if FServices.Logic.ParseSetText(AAnswer, mSet) then
  begin
    mFrame.SetData(mSet);
  end
  else
  begin
    mFrame.ShowState(TAtlasComponentsState.Failed, TAtlasComponentsStrings.Text(
      TAtlasComponentsView.FailureText(TThread.GetTickCount64 - FStarted)));
  end;
end;

procedure TAtlasComponentsService.RefreshClick(Sender: TObject);
begin
  Refresh;
end;

procedure TAtlasComponentsService.SaveClick(Sender: TObject);
var
  mSelf: IAtlasDialogFlow;
  mProject: string;
  mStarted: Boolean;
begin
  FSavePoll.Enabled := False;
  mProject := ProjectFile;
  mSelf := Self;
  mStarted := (mProject <> '') and Assigned(FServices.Run) and FServices.Run(TAtlasComponentsView.cSbomCommand,
    FServices.Logic.SbomArguments(mProject, FServices.Configuration(), FServices.Platform(),
      FServices.Format()),
    cSbomTimeoutMs,
    procedure(AAnswer: string)
    begin
      if not mSelf.Closed then
      begin
        SbomArrived(AAnswer);
      end;
    end);
  if not mStarted then
  begin
    FServices.Message(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.SbomFailed));
  end;
end;

procedure TAtlasComponentsService.SbomArrived(const AAnswer: string);
var
  mFile: string;
  mCount: Integer;
begin
  if FServices.Logic.IsPending(AAnswer) then
  begin
    // Der Server bildet die Stückliste noch im Hintergrund: später nachfragen.
    FSavePoll.Enabled := True;
  end
  else if FServices.Logic.ParseSbom(AAnswer, mFile, mCount) and (mFile <> '') then
  begin
    FServices.Message(TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.SbomWritten, [mFile, mCount]));
  end
  else
  begin
    FServices.Message(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.SbomFailed));
  end;
end;

/// <summary>Datei für den CSV-Export erfragen; Vorschlag „<Projekt>-komponenten.csv“ im Ordner des Projekts.</summary>
function AskCsvFile(const AProject: string; out AFileName: string): Boolean;
var
  mDialog: TSaveDialog;
begin
  AFileName := '';
  mDialog := TSaveDialog.Create(nil);
  try
    mDialog.Title := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.CsvTitle);
    mDialog.Filter := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.CsvFilter);
    mDialog.DefaultExt := TAtlasComponentsCsv.cExtension;
    mDialog.Options := mDialog.Options + [ofOverwritePrompt, ofPathMustExist];
    mDialog.InitialDir := ExtractFilePath(AProject);
    mDialog.FileName := TAtlasComponentsCsv.FileName(AProject);
    Result := mDialog.Execute;
    if Result then
    begin
      AFileName := mDialog.FileName;
    end;
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasComponentsService.ExportCsvClick(Sender: TObject);
var
  mKeep: IInterface;
  mFrame: TAtlasComponentsFrame;
  mRows: TAtlasComponentRows;
  mFile: string;
begin
  mFrame := Frame;
  if (mFrame = nil) or (FServices.Files = nil) then
  begin
    Exit;
  end;
  // Meldet sich das Modul ab, solange der Dialog offen ist, lebt das Objekt bis zum Ende dieser Methode.
  mKeep := Self;
  // Die gezeigten Zeilen vor dem Dialog: Filter und Reihenfolge, wie der Benutzer sie gerade sieht.
  mRows := mFrame.ShownRows;
  if (Length(mRows) > 0) and AskCsvFile(ProjectFile, mFile) and not Closed then
  begin
    WriteCsv(mRows, mFile);
  end;
end;

procedure TAtlasComponentsService.WriteCsv(const ARows: TAtlasComponentRows; const AFileName: string);
var
  mFrame: TAtlasComponentsFrame;
  mSetting, mError, mNotice: string;
begin
  mSetting := '';
  if Assigned(FServices.CsvSeparator) then
  begin
    mSetting := FServices.CsvSeparator();
  end;
  if FServices.Files.WriteFile(AFileName, TAtlasComponentsCsv.Bytes(TAtlasComponentsCsv.Text(ARows,
    TAtlasComponentsCsv.Separator(mSetting))), mError) then
  begin
    mNotice := TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.CsvWritten, [AFileName, Length(ARows)]);
  end
  else
  begin
    mNotice := TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.CsvWriteFailed, [AFileName, mError]);
    FServices.Message(mNotice);
  end;
  // Das Fenster kann während des Dialogs geschlossen worden sein.
  mFrame := Frame;
  if mFrame <> nil then
  begin
    mFrame.ShowNotice(mNotice);
  end;
end;

procedure TAtlasComponentsService.OpenFolderClick(Sender: TObject);
var
  mFrame: TAtlasComponentsFrame;
  mRow: TAtlasComponentRow;
  mFolder: string;
begin
  mFrame := Frame;
  if (mFrame = nil) or not mFrame.SelectedRow(mRow) or not Assigned(FServices.OpenFolder) then
  begin
    Exit;
  end;
  mFolder := mRow.Folder;
  if mFolder = '' then
  begin
    mFolder := ExtractFilePath(mRow.FileName);
  end;
  if mFolder <> '' then
  begin
    FServices.OpenFolder(mFolder);
  end;
end;

procedure TAtlasComponentsService.CompleteClick(Sender: TObject);
var
  mFrame: TAtlasComponentsFrame;
  mRow: TAtlasComponentRow;
begin
  mFrame := Frame;
  if (mFrame <> nil) and mFrame.SelectedRow(mRow) and mRow.CanComplete then
  begin
    ShowDetailsDialog(mRow);
  end;
end;

procedure TAtlasComponentsService.ShowDetailsDialog(const ARow: TAtlasComponentRow);
var
  mKeep: IInterface;
  mDetails: TAtlasComponentDetails;
  mDialog: TAtlasComponentDetailsDialog;
  mSaved: Boolean;
begin
  if Busy then
  begin
    Exit;
  end;
  // Meldet sich das Modul ab, solange der Dialog offen ist, lebt das Objekt bis zum Ende dieser Methode.
  mKeep := Self;
  mDetails := Default(TAtlasComponentDetails);
  mDetails.Folder := ARow.Folder;
  mDetails.Name := ARow.Name;
  mDetails.Version := ARow.Version;
  mDetails.License := ARow.License;
  mDetails.Supplier := ARow.Supplier;
  mDetails.Purl := ARow.Purl;
  mDetails.InProject := True;
  Busy := True;
  mDialog := TAtlasComponentDetailsDialog.CreateDialog(nil, mDetails, ProjectFile <> '');
  try
    mDialog.OnSave := SaveDetails;
    mSaved := mDialog.ShowModal = mrOk;
  finally
    mDialog.Free;
    Busy := False;
  end;
  if mSaved and not Closed then
  begin
    FServices.Message(TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.Reloaded, [ARow.Name]));
    Refresh;
  end;
end;

procedure TAtlasComponentsService.SaveDetails(const ADetails: TAtlasComponentDetails;
  const ADone: TAtlasComponentsSaveDone);
var
  mSelf: IAtlasDialogFlow;
  mFile, mText: string;
  mStarted: Boolean;
begin
  mFile := '';
  mSelf := Self;
  if FServices.Files <> nil then
  begin
    mFile := FServices.Files.SettingsFile(ProjectFile, not ADetails.InProject);
  end;
  if mFile = '' then
  begin
    ADone(Fail(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DialogNoFile)));
    Exit;
  end;
  if not FServices.Files.ReadText(mFile, mText) then
  begin
    ADone(Fail(TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.DialogReadFailed, [mFile])));
    Exit;
  end;
  mStarted := Assigned(FServices.Run) and FServices.Run(TAtlasComponentsView.cDetailsCommand,
    FServices.Logic.DetailsArguments(ADetails, mText), cDetailsTimeoutMs,
    procedure(AAnswer: string)
    begin
      if not mSelf.Closed then
      begin
        DetailsArrived(mFile, AAnswer, ADone);
      end;
    end);
  if not mStarted then
  begin
    ADone(Fail(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.NoServer)));
  end;
end;

procedure TAtlasComponentsService.DetailsArrived(const AFileName, AAnswer: string;
  const ADone: TAtlasComponentsSaveDone);
var
  mAnswer: TAtlasDetailsAnswer;
  mOutcome: TAtlasComponentsSaveOutcome;
begin
  if not FServices.Logic.ParseDetails(AAnswer, mAnswer) then
  begin
    ADone(Fail(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.NoAnswer)));
    Exit;
  end;
  if not mAnswer.Ok then
  begin
    ADone(TAtlasComponentsSaveOutcome.Failure(mAnswer.Field, mAnswer.Message, mAnswer.Suggestion));
    Exit;
  end;
  if not FServices.Files.WriteText(AFileName, mAnswer.Text) then
  begin
    ADone(Fail(TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.DialogWriteFailed, [AFileName])));
    Exit;
  end;
  mOutcome := Default(TAtlasComponentsSaveOutcome);
  mOutcome.Ok := True;
  ADone(mOutcome);
end;

end.
