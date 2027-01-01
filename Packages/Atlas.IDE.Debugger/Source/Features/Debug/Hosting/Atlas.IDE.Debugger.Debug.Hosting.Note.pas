/// <summary>„Debug-Zustand festhalten“ (#582, debug.note): hält im angehaltenen Programm den Zustand als Markdown-Notiz
/// fest.</summary>
/// <remarks>
/// „Debug-Zustand festhalten“ (#582, debug.note): Im angehaltenen Programm
/// hält der Befehl Atlas.DebugNote den Zustand als Markdown-Notiz fest
/// (TAtlasDebugNote): Projekt, Ort mit Ausschnitt, Aufrufstapel mit eigenem
/// Code, lokale Variablen und überwachte Ausdrücke (TAtlasIdeDebugNoteValues
/// wertet sie aus, auch ohne offenes Fenster „Variablen“), letzte Exception
/// und die letzten Zeilen des Ereignisprotokolls. Werte geheimer Namen
/// erscheinen als ***.
/// Die Notiz kommt in die Zwischenablage, mit debug.note.saveFile auch als
/// Datei in den Ordner „debug-notizen“ neben dem Projekt
/// (TAtlasDataFile.Write: UTF-8 ohne BOM, Ordner wird angelegt).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Note;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.Variables,
  Atlas.IDE.Debugger.Debug.Hosting.NoteValues,
  Atlas.IDE.Debugger.Debug.Contract.Note,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.Report;

type
  /// <summary>Dienste von Base (gesetzt von der Komposition).</summary>
  TAtlasDebugNoteServices = record
    Message: TProc<string>;
    Session: TAtlasVariablesSessionFunc;
    Run: TAtlasVariablesRunner;
  end;

  TAtlasIdeDebugNote = class
  private
    FDebug: TAtlasDebugContext;
    FReport: TAtlasIdeDebugReport;
    FServices: TAtlasDebugNoteServices;
    FValues: TAtlasIdeDebugNoteValues;
    /// <summary>Schreibt AText in die Meldungsansicht, falls vorhanden.</summary>
    procedure Say(const AText: string);
    /// <summary>Baut aus AData die Notiz, legt sie in die Zwischenablage und speichert sie je nach Einstellung als
    /// Datei.</summary>
    procedure Deliver(const AData: TAtlasDebugNoteData);
    /// <summary>Sind die Werte da, geht die Notiz mit ihnen hinaus.</summary>
    function Collected(const AData: TAtlasDebugNoteData): TAtlasNoteValuesDone;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AReport: TAtlasIdeDebugReport);
    /// <summary>Teil starten mit den Diensten AServices.</summary>
    procedure Start(const AServices: TAtlasDebugNoteServices);
    /// <summary>Beendet den Teil und gibt die Werte frei.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    /// <summary>Befehl Atlas.DebugNote: Notiz des aktuellen Halts.</summary>
    procedure Execute;
    /// <summary>Ordner der Notizen neben dem Projekt AProject und Datei zur Zeit ATime.</summary>
    function FileOf(const AProject: string; ATime: TDateTime): string;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  System.IOUtils,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Debugger.Debug.Hosting.NoteTexts;

{ TAtlasIdeDebugNote }

constructor TAtlasIdeDebugNote.Create(ADebug: TAtlasDebugContext; AReport: TAtlasIdeDebugReport);
begin
  inherited Create;
  FDebug := ADebug;
  FReport := AReport;
end;

function TAtlasIdeDebugNote.Collected(const AData: TAtlasDebugNoteData): TAtlasNoteValuesDone;
var
  mData: TAtlasDebugNoteData;
begin
  mData := AData;
  Result :=
    procedure(const ALocals, AWatches: TAtlasDebugNoteValues)
    begin
      mData.Locals := ALocals;
      mData.Watches := AWatches;
      Deliver(mData);
    end;
end;

{ TAtlasIdeDebugNote }

procedure TAtlasIdeDebugNote.Start(const AServices: TAtlasDebugNoteServices);
begin
  FServices := AServices;
  if FValues = nil then
  begin
    FValues := TAtlasIdeDebugNoteValues.Create(FDebug, AServices.Session, AServices.Run);
  end;
end;

procedure TAtlasIdeDebugNote.Release;
begin
  // Eine laufende Sammlung endet ohne Rückruf.
  FreeAndNil(FValues);
  FServices := Default(TAtlasDebugNoteServices);
end;

function TAtlasIdeDebugNote.Started: Boolean;
begin
  Result := FValues <> nil;
end;

procedure TAtlasIdeDebugNote.Say(const AText: string);
begin
  if Assigned(FServices.Message) then
  begin
    FServices.Message(AText);
  end;
end;

procedure TAtlasIdeDebugNote.Execute;
var
  mData: TAtlasDebugNoteData;
begin
  if FValues = nil then
  begin
    Exit;
  end;
  if FValues.Busy then
  begin
    Say(TAtlasNoteStrings.Text(TAtlasNoteTextId.NoteBusy));
    Exit;
  end;
  if not FReport.NoteData(mData) then
  begin
    Say(TAtlasNoteStrings.Text(TAtlasNoteTextId.NoteNotStopped));
    Exit;
  end;
  FValues.Collect(mData.FileName, mData.Line, Collected(mData));
end;

function TAtlasIdeDebugNote.FileOf(const AProject: string; ATime: TDateTime): string;
begin
  Result := TPath.Combine(TPath.Combine(ExtractFileDir(AProject), TAtlasNoteStrings.Text(TAtlasNoteTextId.NoteFolder)),
    FReport.NoteFileName(ATime));
end;

procedure TAtlasIdeDebugNote.Deliver(const AData: TAtlasDebugNoteData);
var
  mData: TAtlasDebugNoteData;
begin
  mData := AData;
  // Der Rückruf kommt aus dem Takt oder der Antwort des Servers: abgesichert wie ein Befehl.
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    var
      mMarkdown, mFile: string;
    begin
      mMarkdown := FDebug.StopLogic.Note.NoteMarkdown(mData, TAtlasIdeDebugReport.NoteTexts);
      Clipboard.AsText := mMarkdown;
      if not TAtlasDebuggerSettings.Current.DebugNoteSaveFile or (mData.Project = '') then
      begin
        Say(TAtlasNoteStrings.Text(TAtlasNoteTextId.NoteCopied));
        Exit;
      end;
      mFile := FileOf(mData.Project, mData.Time);
      try
        TAtlasDataFile.Write(mFile, mMarkdown);
        Say(TAtlasNoteStrings.Fmt(TAtlasNoteTextId.NoteSaved, [mFile]));
      except
        on E: Exception do
          Say(TAtlasNoteStrings.Fmt(TAtlasNoteTextId.NoteSaveFailed, [mFile, E.Message]));
      end;
    end);
end;

end.
