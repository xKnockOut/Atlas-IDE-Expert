/// <summary>Fenster „Atlas Components“ in der IDE: zeigt das Fenster und liest die Stückliste des aktiven Projekts vom
/// Server.</summary>
/// <remarks>
/// Fenster „Atlas Components“ (#3618) in der IDE:
/// - ShowWindow zeigt das Fenster (Befehl der Palette und Eintrag im Untermenü „Build“) und liest die Stückliste des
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
///   Shell als TAtlasComponentsServices herein und nimmt sie beim Abmelden zurück (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Components.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Components.Contract;

type
  TAtlasIdeComponents = class
  private class var
    FState: TObject;
  public
    /// <summary>Legt den Zustand mit den Diensten AServices an.</summary>
    class procedure Install(const AServices: TAtlasComponentsServices); static;
    /// <summary>Gibt den Zustand und das Fenster frei.</summary>
    class procedure Uninstall; static;
    /// <summary>Fenster zeigen und die Stückliste lesen.</summary>
    class procedure ShowWindow; static;
    /// <summary>Liste neu lesen, wenn das Fenster offen ist (nach einem Wechsel von Projekt oder Konfiguration).
    /// </summary>
    class procedure RefreshIfVisible; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Fenster schließen, wenn es offen ist (Funktion abgeschaltet).</summary>
    class procedure HideWindow; static;
  end;

implementation

uses
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Dialogs,
  Atlas.IDE.Build.Components.Hosting.View,
  Atlas.IDE.Build.Components.Hosting.Csv,
  Atlas.IDE.Build.Components.Hosting.Dialog,
  Atlas.IDE.Build.Components.Hosting.Frame,
  Atlas.IDE.Build.Components.Hosting.Texts,
  Atlas.IDE.Build.Components.Hosting.Window;

const
  /// <summary>Lesen der Stückliste braucht den Index des Projekts; die Grenze gilt nur einer hängenden Verbindung.
  /// </summary>
  cComponentsTimeoutMs = 120000;
  cDetailsTimeoutMs = 30000;
  cSbomTimeoutMs = 120000;

type
  TComponentsState = class
  private
    FServices: TAtlasComponentsServices;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    FActive: Boolean;
    FDialogOpen: Boolean;
    /// <summary>Nachfrage, solange der Server ermittelt.</summary>
    FPoll: TTimer;
    /// <summary>Start der laufenden Anfrage (TThread.GetTickCount64).</summary>
    FStarted: UInt64;
    /// <summary>Nachfrage, solange der Server die Stückliste zum Speichern bildet.</summary>
    FSavePoll: TTimer;
    procedure PollTimer(Sender: TObject);
    procedure SavePollTimer(Sender: TObject);
    function ProjectFile: string;
    procedure Wire(AFrame: TAtlasComponentsFrame);
    procedure ComponentsArrived(ARequest: Integer; const AAnswer: string);
    procedure SbomArrived(const AAnswer: string);
    procedure RefreshClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure ExportCsvClick(Sender: TObject);
    procedure WriteCsv(const ARows: TAtlasComponentRows; const AFileName: string);
    procedure CompleteClick(Sender: TObject);
    procedure OpenFolderClick(Sender: TObject);
    procedure SaveDetails(const ADetails: TAtlasComponentDetails; const ADone: TAtlasComponentsSaveDone);
    /// <summary>Schreibt den neuen Text aus AAnswer in AFileName, die Datei, deren Text der Server bekommen
    /// hat.</summary>
    procedure DetailsArrived(const AFileName, AAnswer: string; const ADone: TAtlasComponentsSaveDone);
    procedure ShowDetailsDialog(const ARow: TAtlasComponentRow);
  public
    constructor Create(const AServices: TAtlasComponentsServices);
    destructor Destroy; override;
    procedure Refresh;
    procedure Show;
  end;

/// <summary>Fehlschlag ohne Feld und ohne Vorschlag.</summary>
function Fail(const AMessage: string): TAtlasComponentsSaveOutcome;
begin
  Result := TAtlasComponentsSaveOutcome.Failure('', AMessage, '');
end;

{ TComponentsState }

constructor TComponentsState.Create(const AServices: TAtlasComponentsServices);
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
  FActive := True;
  FPoll := TTimer.Create(nil);
  FPoll.Enabled := False;
  FPoll.Interval := TAtlasComponentsView.cPollMs;
  FPoll.OnTimer := PollTimer;
  FSavePoll := TTimer.Create(nil);
  FSavePoll.Enabled := False;
  FSavePoll.Interval := TAtlasComponentsView.cPollMs;
  FSavePoll.OnTimer := SavePollTimer;
  TAtlasIdeComponentsWindow.Prepare;
  TAtlasIdeComponentsWindow.OnFrame :=
    procedure(AFrame: TAtlasComponentsFrame)
    begin
      Wire(AFrame);
      Refresh;
    end;
end;

destructor TComponentsState.Destroy;
var
  mFrame: TAtlasComponentsFrame;
begin
  FActive := False;
  // Spätere Antworten gehören keinem Aufruf mehr.
  Inc(FRequest);
  FPoll.Free;
  FSavePoll.Free;
  TAtlasIdeComponentsWindow.OnFrame := nil;
  mFrame := TAtlasIdeComponentsWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.OnRefresh := nil;
    mFrame.OnSave := nil;
    mFrame.OnComplete := nil;
    mFrame.OnOpenFolder := nil;
    mFrame.OnExportCsv := nil;
  end;
  inherited;
end;

function TComponentsState.ProjectFile: string;
begin
  Result := '';
  if Assigned(FServices.Project) then
  begin
    Result := FServices.Project();
  end;
end;

procedure TComponentsState.Wire(AFrame: TAtlasComponentsFrame);
begin
  AFrame.Logic := FServices.Logic;
  AFrame.OnRefresh := RefreshClick;
  AFrame.OnSave := SaveClick;
  AFrame.OnComplete := CompleteClick;
  AFrame.OnOpenFolder := OpenFolderClick;
  AFrame.OnExportCsv := ExportCsvClick;
end;

procedure TComponentsState.Show;
var
  mFrame: TAtlasComponentsFrame;
begin
  mFrame := TAtlasIdeComponentsWindow.Show;
  if mFrame = nil then
  begin
    Exit;
  end;
  Wire(mFrame);
  Refresh;
end;

procedure TComponentsState.PollTimer(Sender: TObject);
begin
  FPoll.Enabled := False;
  if FActive then
  begin
    Refresh;
  end;
end;

procedure TComponentsState.SavePollTimer(Sender: TObject);
begin
  FSavePoll.Enabled := False;
  if FActive then
  begin
    SaveClick(nil);
  end;
end;

procedure TComponentsState.Refresh;
var
  mFrame: TAtlasComponentsFrame;
  mProject: string;
  mRequest: Integer;
  mStarted: Boolean;
begin
  FPoll.Enabled := False;
  mFrame := TAtlasIdeComponentsWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  Inc(FRequest);
  mRequest := FRequest;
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
      ComponentsArrived(mRequest, AAnswer);
    end);
  if not mStarted then
  begin
    mFrame.ShowState(TAtlasComponentsState.Failed, TAtlasComponentsStrings.Text(TAtlasComponentsTextId.NoServer));
  end;
end;

procedure TComponentsState.ComponentsArrived(ARequest: Integer; const AAnswer: string);
var
  mFrame: TAtlasComponentsFrame;
  mSet: TAtlasComponentsSet;
begin
  mFrame := TAtlasIdeComponentsWindow.ExistingFrame;
  if not FActive or (ARequest <> FRequest) or (mFrame = nil) then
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

procedure TComponentsState.RefreshClick(Sender: TObject);
begin
  Refresh;
end;

procedure TComponentsState.SaveClick(Sender: TObject);
var
  mProject: string;
  mStarted: Boolean;
begin
  FSavePoll.Enabled := False;
  mProject := ProjectFile;
  mStarted := (mProject <> '') and Assigned(FServices.Run) and FServices.Run(TAtlasComponentsView.cSbomCommand,
    FServices.Logic.SbomArguments(mProject, FServices.Configuration(), FServices.Platform(),
      FServices.Format()),
    cSbomTimeoutMs,
    procedure(AAnswer: string)
    begin
      SbomArrived(AAnswer);
    end);
  if not mStarted then
  begin
    FServices.Message(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.SbomFailed));
  end;
end;

procedure TComponentsState.SbomArrived(const AAnswer: string);
var
  mFile: string;
  mCount: Integer;
begin
  if not FActive then
  begin
    Exit;
  end;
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

procedure TComponentsState.ExportCsvClick(Sender: TObject);
var
  mFrame: TAtlasComponentsFrame;
  mRows: TAtlasComponentRows;
  mFile: string;
begin
  mFrame := TAtlasIdeComponentsWindow.ExistingFrame;
  if (mFrame = nil) or (FServices.Files = nil) then
  begin
    Exit;
  end;
  // Die gezeigten Zeilen vor dem Dialog: Filter und Reihenfolge, wie der Benutzer sie gerade sieht.
  mRows := mFrame.ShownRows;
  if (Length(mRows) > 0) and AskCsvFile(ProjectFile, mFile) and FActive then
  begin
    WriteCsv(mRows, mFile);
  end;
end;

procedure TComponentsState.WriteCsv(const ARows: TAtlasComponentRows; const AFileName: string);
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
  mFrame := TAtlasIdeComponentsWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.ShowNotice(mNotice);
  end;
end;

procedure TComponentsState.OpenFolderClick(Sender: TObject);
var
  mFrame: TAtlasComponentsFrame;
  mRow: TAtlasComponentRow;
  mFolder: string;
begin
  mFrame := TAtlasIdeComponentsWindow.ExistingFrame;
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

procedure TComponentsState.CompleteClick(Sender: TObject);
var
  mFrame: TAtlasComponentsFrame;
  mRow: TAtlasComponentRow;
begin
  mFrame := TAtlasIdeComponentsWindow.ExistingFrame;
  if (mFrame <> nil) and mFrame.SelectedRow(mRow) and mRow.CanComplete then
  begin
    ShowDetailsDialog(mRow);
  end;
end;

procedure TComponentsState.ShowDetailsDialog(const ARow: TAtlasComponentRow);
var
  mDetails: TAtlasComponentDetails;
  mDialog: TAtlasComponentDetailsDialog;
  mSaved: Boolean;
begin
  if FDialogOpen then
  begin
    Exit;
  end;
  mDetails := Default(TAtlasComponentDetails);
  mDetails.Folder := ARow.Folder;
  mDetails.Name := ARow.Name;
  mDetails.Version := ARow.Version;
  mDetails.License := ARow.License;
  mDetails.Supplier := ARow.Supplier;
  mDetails.Purl := ARow.Purl;
  mDetails.InProject := True;
  FDialogOpen := True;
  mDialog := TAtlasComponentDetailsDialog.CreateDialog(nil, mDetails, ProjectFile <> '');
  try
    mDialog.OnSave := SaveDetails;
    mSaved := mDialog.ShowModal = mrOk;
  finally
    mDialog.Free;
    FDialogOpen := False;
  end;
  if mSaved and FActive then
  begin
    FServices.Message(TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.Reloaded, [ARow.Name]));
    Refresh;
  end;
end;

procedure TComponentsState.SaveDetails(const ADetails: TAtlasComponentDetails; const ADone: TAtlasComponentsSaveDone);
var
  mFile, mText: string;
  mStarted: Boolean;
begin
  mFile := '';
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
      DetailsArrived(mFile, AAnswer, ADone);
    end);
  if not mStarted then
  begin
    ADone(Fail(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.NoServer)));
  end;
end;

procedure TComponentsState.DetailsArrived(const AFileName, AAnswer: string; const ADone: TAtlasComponentsSaveDone);
var
  mAnswer: TAtlasDetailsAnswer;
  mOutcome: TAtlasComponentsSaveOutcome;
begin
  if not FActive then
  begin
    Exit;
  end;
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

{ TAtlasIdeComponents }

class procedure TAtlasIdeComponents.Install(const AServices: TAtlasComponentsServices);
begin
  FreeAndNil(FState);
  FState := TComponentsState.Create(AServices);
end;

class procedure TAtlasIdeComponents.Uninstall;
begin
  FreeAndNil(FState);
  TAtlasIdeComponentsWindow.Release;
end;

class procedure TAtlasIdeComponents.ShowWindow;
begin
  if FState <> nil then
  begin
    TComponentsState(FState).Show;
  end;
end;

class procedure TAtlasIdeComponents.RefreshIfVisible;
begin
  if (FState <> nil) and TAtlasIdeComponentsWindow.Visible then
  begin
    TComponentsState(FState).Refresh;
  end;
end;

class procedure TAtlasIdeComponents.ThemeChanged;
begin
  TAtlasIdeComponentsWindow.ApplyTheme;
end;

class procedure TAtlasIdeComponents.HideWindow;
begin
  TAtlasIdeComponentsWindow.Hide;
end;

end.
