/// <summary>„Projektoptionen vergleichen …“ in der IDE: Tabelle vom Server holen, Dialog zeigen und bei Wechseln neu
/// laden.</summary>
/// <remarks>
/// „Projektoptionen vergleichen …“ (#525) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): die Projekte der Gruppe bestimmen, die Tabelle des
///   aktiven Projekts über atlas.server.projectOptions im Hintergrund holen, danach der modale Dialog
///   (Atlas.IDE.Build.ProjectOptions.Hosting.Dialog).
/// - Wechselt der Benutzer Projekt oder Basisspalte, holt der Dialog die Tabelle neu; eine ältere Antwort nach einer
///   neueren Anfrage fällt weg, ebenso jede Antwort nach dem Schließen.
/// - Dienste (Befehl im Hintergrund, Projekte der Gruppe, Meldungen) reicht die Shell als
///   TAtlasProjectOptionsServices herein und nimmt sie beim Abmelden zurück (Regel 3).
/// - Bearbeiten (#3875): Mit Schreibvertrag legt ShowDialog eine Sitzung an und gibt sie beim Schließen frei. Uninstall
///   nimmt sie dem offenen Dialog weg und gibt sie frei; danach erreicht nichts mehr die Projekte der IDE.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.ProjectOptions.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.IDE.Build.ProjectOptions.Hosting.Edit;

type
  TAtlasIdeProjectOptions = class
  private class var
    FServices: TAtlasProjectOptionsServices;
    FInstalled: Boolean;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Ein Aufruf vom Holen bis zum Schließen; ein zweiter solange tut nichts.</summary>
    FBusy: Boolean;
    /// <summary>Der offene Dialog oder nil.</summary>
    FDialog: TObject;
    /// <summary>Bearbeitungssitzung des offenen Dialogs oder nil (ohne Schreibvertrag).</summary>
    FSession: TAtlasProjectOptionsSession;
  private
    /// <summary>Gibt AText als Meldung aus.</summary>
    class procedure Message(const AText: string); static;
    /// <summary>Schickt atlas.server.projectOptions für AProjects (mit AWithBase auch die Spalte „Basis“); False, wenn
    /// ein Dienst fehlt.</summary>
    class function Run(const AProjects: TArray<string>; AWithBase: Boolean; const ADone: TProc<string>): Boolean;
      static;
    /// <summary>Übernimmt die erste Antwort zur Anfrage ARequest, wenn sie noch gilt, und zeigt den Dialog danach im
    /// Hauptthread.</summary>
    class procedure FirstArrived(ARequest: Integer; const AProjects: TArray<string>; const AAnswer: string); static;
    /// <summary>Zeigt den modalen Dialog für AProjects mit der Tabelle AView.</summary>
    class procedure ShowDialog(const AProjects: TArray<string>; const AView: TAtlasProjectOptionsView); static;
    /// <summary>Lädt die Tabelle für AProjects im offenen Dialog neu.</summary>
    class procedure Load(const AProjects: TArray<string>; AWithBase: Boolean); static;
    /// <summary>Zeigt die Antwort zur Anfrage ARequest im Dialog, wenn sie noch gilt; sonst den Fehler.</summary>
    class procedure LoadArrived(ARequest: Integer; const AAnswer: string); static;
  public
    /// <summary>Übernimmt die Dienste AServices.</summary>
    class procedure Install(const AServices: TAtlasProjectOptionsServices); static;
    /// <summary>Vergisst die Dienste, löst die Sitzung vom Dialog und gibt sie frei; offene Antworten bleiben
    /// wirkungslos.</summary>
    class procedure Uninstall; static;
    /// <summary>Sitzung (mit Schreibvertrag) und Dialog anlegen und als offenen Dialog merken; ShowDialog zeigt ihn
    /// danach modal. Öffentlich für Tests von Uninstall bei offenem Dialog.</summary>
    class function OpenDialog(const AProjects: TArray<string>; const AView: TAtlasProjectOptionsView): TObject;
      static;
    /// <summary>Gegenstück zu OpenDialog: Dialog und Sitzung freigeben, spätere Antworten verwerfen.</summary>
    class procedure CloseDialog(ADialog: TObject); static;
    /// <summary>Tabelle des aktiven Projekts holen und den Dialog zeigen.</summary>
    class procedure Execute; static;
  end;

implementation

uses
  System.UITypes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Build.ProjectOptions.Hosting.Dialog,
  Atlas.IDE.Build.ProjectOptions.Hosting.Texts;

const
  cCommand = 'atlas.server.projectOptions';
  /// <summary>Die Projektdateien liest der Server von der Platte; das geht schnell. Die Grenze gilt nur einer
  /// hängenden Verbindung.</summary>
  cTimeoutMs = 30000;

{ TAtlasIdeProjectOptions }

class procedure TAtlasIdeProjectOptions.Install(const AServices: TAtlasProjectOptionsServices);
begin
  FServices := AServices;
  FInstalled := True;
  FBusy := False;
end;

class procedure TAtlasIdeProjectOptions.Uninstall;
begin
  FInstalled := False;
  FServices := Default(TAtlasProjectOptionsServices);
  // Spätere Antworten gehören keinem Aufruf mehr.
  Inc(FRequest);
  // Der offene Dialog bleibt bis zum Schließen stehen, schreibt aber nicht mehr (Regel 3).
  if FDialog <> nil then
  begin
    TAtlasProjectOptionsDialog(FDialog).DetachSession;
  end;
  FreeAndNil(FSession);
  FDialog := nil;
  FBusy := False;
end;

class procedure TAtlasIdeProjectOptions.Message(const AText: string);
var
  mSink: TProc<string>;
begin
  // Ohne Meldungsansicht (Abbau läuft: Uninstall leert die Dienste) bleibt die Meldung still.
  mSink := FServices.Message;
  if Assigned(mSink) then
  begin
    mSink(AText);
  end;
end;

class function TAtlasIdeProjectOptions.Run(const AProjects: TArray<string>; AWithBase: Boolean;
  const ADone: TProc<string>): Boolean;
begin
  Result := FInstalled and Assigned(FServices.Run) and Assigned(FServices.Logic.Arguments) and
    Assigned(FServices.Logic.Read) and
    FServices.Run(cCommand, FServices.Logic.Arguments(AProjects, AWithBase), cTimeoutMs, ADone);
end;

class procedure TAtlasIdeProjectOptions.Execute;
var
  mProjects: TArray<string>;
  mRequest: Integer;
begin
  if not FInstalled or FBusy then
  begin
    Exit;
  end;
  mProjects := nil;
  if Assigned(FServices.Projects) then
  begin
    mProjects := FServices.Projects();
  end;
  if Length(mProjects) = 0 then
  begin
    Message(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.NoProject));
    Exit;
  end;
  Inc(FRequest);
  mRequest := FRequest;
  FBusy := True;
  if not Run([mProjects[0]], False,
    procedure(AAnswer: string)
    begin
      FirstArrived(mRequest, mProjects, AAnswer);
    end) then
  begin
    FBusy := False;
    Message(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.NoServer));
  end;
end;

class procedure TAtlasIdeProjectOptions.FirstArrived(ARequest: Integer; const AProjects: TArray<string>;
  const AAnswer: string);
var
  mView: TAtlasProjectOptionsView;
begin
  if not FInstalled or (ARequest <> FRequest) then
  begin
    Exit;
  end;
  if not FServices.Logic.Read(AAnswer, mView) then
  begin
    FBusy := False;
    Message(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.NoAnswer));
    Exit;
  end;
  // Modal erst nach der Antwort: nicht im Rückruf des Servers selbst.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if FInstalled and (ARequest = FRequest) then
      begin
        ShowDialog(AProjects, mView);
      end
      else
      begin
        FBusy := False;
      end;
    end);
end;

class function TAtlasIdeProjectOptions.OpenDialog(const AProjects: TArray<string>;
  const AView: TAtlasProjectOptionsView): TObject;
var
  mDialog: TAtlasProjectOptionsDialog;
  mLoad: TAtlasProjectOptionsLoad;
begin
  FreeAndNil(FSession);
  // Ohne Schreibvertrag bleibt das Fenster nur lesend.
  if FServices.Store.Assigned then
  begin
    FSession := TAtlasProjectOptionsSession.Create(FServices.Store);
  end;
  // Die Sitzung fällt auch weg, wenn schon das Anlegen des Dialogs scheitert.
  try
    mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, AProjects, AView, FSession);
  except
    FreeAndNil(FSession);
    raise;
  end;
  mLoad := Load;
  mDialog.OnLoad := mLoad;
  FDialog := mDialog;
  Result := mDialog;
end;

class procedure TAtlasIdeProjectOptions.CloseDialog(ADialog: TObject);
begin
  // Antworten, die später kommen, finden keinen Dialog mehr.
  FDialog := nil;
  Inc(FRequest);
  ADialog.Free;
  // Ungespeicherte Änderungen bleiben in der IDE (Projekt geändert); nur das Journal fällt weg.
  FreeAndNil(FSession);
end;

class procedure TAtlasIdeProjectOptions.ShowDialog(const AProjects: TArray<string>;
  const AView: TAtlasProjectOptionsView);
var
  mDialog: TObject;
begin
  try
    mDialog := OpenDialog(AProjects, AView);
    try
      TAtlasProjectOptionsDialog(mDialog).ShowModal;
    finally
      CloseDialog(mDialog);
    end;
  finally
    FBusy := False;
  end;
end;

class procedure TAtlasIdeProjectOptions.Load(const AProjects: TArray<string>; AWithBase: Boolean);
var
  mRequest: Integer;
begin
  if not FInstalled or (FDialog = nil) then
  begin
    Exit;
  end;
  Inc(FRequest);
  mRequest := FRequest;
  if not Run(AProjects, AWithBase,
    procedure(AAnswer: string)
    begin
      LoadArrived(mRequest, AAnswer);
    end) then
  begin
    TAtlasProjectOptionsDialog(FDialog).ShowError(
      TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.NoServer));
  end;
end;

class procedure TAtlasIdeProjectOptions.LoadArrived(ARequest: Integer; const AAnswer: string);
var
  mView: TAtlasProjectOptionsView;
begin
  if not FInstalled or (FDialog = nil) or (ARequest <> FRequest) then
  begin
    Exit;
  end;
  if FServices.Logic.Read(AAnswer, mView) then
  begin
    TAtlasProjectOptionsDialog(FDialog).ShowView(mView);
  end
  else
  begin
    TAtlasProjectOptionsDialog(FDialog).ShowError(
      TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.NoAnswer));
  end;
end;

end.
