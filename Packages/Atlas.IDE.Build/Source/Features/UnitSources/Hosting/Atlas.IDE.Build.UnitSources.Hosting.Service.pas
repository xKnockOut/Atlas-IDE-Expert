/// <summary>„Suchpfad-Doktor …“ in der IDE: Bericht im Hintergrund holen und den Dialog zeigen.</summary>
/// <remarks>
/// „Suchpfad-Doktor …“ (#2624) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): die aktive Projektdatei bestimmen, den Server über
///   atlas.server.unitSources im Hintergrund den Bericht bilden lassen und danach den modalen Dialog
///   (Atlas.IDE.Build.UnitSources.Hosting.Dialog) zeigen.
/// - „Aktualisieren“ im Dialog holt den Bericht neu (auch mit Units ohne Auffälligkeit) und setzt ihn in den offenen
///   Dialog; ein Aufruf nach dem Schließen oder eine neuere Anfrage macht eine Antwort wirkungslos.
/// - Ordner öffnen, Suchpfad ändern und Dateien löschen reicht die Shell als TAtlasUnitSourcesServices herein; die
///   Shell nimmt sie beim Abmelden zurück (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.UnitSources.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.UnitSources.Contract,
  Atlas.IDE.Build.UnitSources.Hosting.Dialog;

type
  TAtlasIdeUnitSources = class
  private class var
    FServices: TAtlasUnitSourcesServices;
    FInstalled: Boolean;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Ein Aufruf vom Holen bis zum Schließen; ein zweiter solange tut nichts.</summary>
    FBusy: Boolean;
    /// <summary>Der offene Dialog; nil außerhalb von ShowDialog.</summary>
    FDialog: TAtlasUnitSourcesDialog;
  private
    /// <summary>Beendet die Anfrage und meldet AText.</summary>
    class procedure Finish(const AText: string); static;
    /// <summary>Lässt den Server den Bericht für AProject bilden (AAll: auch Units ohne Auffälligkeit); ADone bekommt
    /// ihn.</summary>
    class function Fetch(const AProject: string; AAll: Boolean; const ADone: TProc<TAtlasUnitSourcesReport>): Boolean;
      static;
    /// <summary>Der Bericht der Anfrage ARequest ist da: im Hauptthread den Dialog zeigen; veraltete Antworten fallen
    /// weg.</summary>
    class procedure ReportArrived(ARequest: Integer; const AProject: string;
      const AReport: TAtlasUnitSourcesReport); static;
    /// <summary>Zeigt den modalen Dialog mit dem Bericht AReport.</summary>
    class procedure ShowDialog(const AProject: string; const AReport: TAtlasUnitSourcesReport); static;
    /// <summary>Dienste des Dialogs aus den Diensten der Shell.</summary>
    class function DialogHooks: TAtlasUnitSourcesDialogHooks; static;
    /// <summary>Holt den Bericht neu und setzt ihn in den offenen Dialog.</summary>
    class procedure Reload(AProject: string; AAll: Boolean); static;
    /// <summary>Setzt den neuen Bericht der Anfrage ARequest in den offenen Dialog; eine unlesbare Antwort (leerer
    /// Bericht) zeigt er als Fehler.</summary>
    class procedure Reloaded(ARequest: Integer; const AReport: TAtlasUnitSourcesReport); static;
  public
    /// <summary>Merkt die Dienste AServices.</summary>
    class procedure Install(const AServices: TAtlasUnitSourcesServices); static;
    /// <summary>Vergisst die Dienste; spätere Antworten bleiben wirkungslos.</summary>
    class procedure Uninstall; static;
    /// <summary>Bericht des aktiven Projekts holen und den Dialog zeigen.</summary>
    class procedure Execute; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Build.UnitSources.Hosting.Texts;

const
  cCommand = 'atlas.server.unitSources';
  /// <summary>Wartezeit auf die Antwort: Der Server liest Ordner und Dateidaten; die Grenze gilt nur einer hängenden
  /// Verbindung.</summary>
  cTimeoutMs = 60000;

{ TAtlasIdeUnitSources }

class procedure TAtlasIdeUnitSources.Install(const AServices: TAtlasUnitSourcesServices);
begin
  FServices := AServices;
  FInstalled := True;
  FBusy := False;
end;

class procedure TAtlasIdeUnitSources.Uninstall;
begin
  FInstalled := False;
  FServices := Default(TAtlasUnitSourcesServices);
  // Spätere Antworten gehören keinem Aufruf mehr.
  Inc(FRequest);
  FBusy := False;
  FDialog := nil;
end;

class procedure TAtlasIdeUnitSources.Finish(const AText: string);
begin
  FBusy := False;
  // Ohne Meldungsansicht (Abbau läuft: Uninstall leert die Dienste) bleibt die Meldung still.
  if not Assigned(FServices.Message) then
  begin
    Exit;
  end;
  FServices.Message(AText);
end;

class function TAtlasIdeUnitSources.Fetch(const AProject: string; AAll: Boolean;
  const ADone: TProc<TAtlasUnitSourcesReport>): Boolean;
var
  mLogic: IAtlasUnitSourcesLogic;
begin
  // Für den Rückruf festhalten: Kommt die Antwort erst nach Uninstall, sind die Dienste schon leer.
  mLogic := FServices.Logic;
  Result := Assigned(FServices.Run) and (mLogic <> nil) and
    FServices.Run(cCommand, mLogic.Arguments(AProject, AAll), cTimeoutMs,
      procedure(AAnswer: string)
      var
        mReport: TAtlasUnitSourcesReport;
      begin
        // Eine unlesbare Antwort kommt als leerer Bericht ohne Einträge und ohne Projekt.
        if not mLogic.Read(AAnswer, mReport) then
        begin
          mReport := Default(TAtlasUnitSourcesReport);
        end;
        ADone(mReport);
      end);
end;

class procedure TAtlasIdeUnitSources.Execute;
var
  mProject: string;
  mRequest: Integer;
begin
  if not FInstalled or FBusy then
  begin
    Exit;
  end;
  mProject := '';
  if Assigned(FServices.Project) then
  begin
    mProject := FServices.Project();
  end;
  if mProject = '' then
  begin
    Finish(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.NoProject));
    Exit;
  end;
  Inc(FRequest);
  mRequest := FRequest;
  FBusy := True;
  if not Fetch(mProject, False,
    procedure(AReport: TAtlasUnitSourcesReport)
    begin
      ReportArrived(mRequest, mProject, AReport);
    end) then
  begin
    Finish(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.NoServer));
  end;
end;

class procedure TAtlasIdeUnitSources.ReportArrived(ARequest: Integer; const AProject: string;
  const AReport: TAtlasUnitSourcesReport);
begin
  if not FInstalled or (ARequest <> FRequest) then
  begin
    Exit;
  end;
  if AReport.Project = '' then
  begin
    Finish(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.NoAnswer));
    Exit;
  end;
  // Modal erst nach der Antwort: nicht im Rückruf des Servers selbst.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if FInstalled and (ARequest = FRequest) then
      begin
        ShowDialog(AProject, AReport);
      end
      else
      begin
        FBusy := False;
      end;
    end);
end;

class procedure TAtlasIdeUnitSources.Reload(AProject: string; AAll: Boolean);
var
  mRequest: Integer;
begin
  Inc(FRequest);
  mRequest := FRequest;
  if not Fetch(AProject, AAll,
    procedure(AReport: TAtlasUnitSourcesReport)
    begin
      Reloaded(mRequest, AReport);
    end) and (FDialog <> nil) then
  begin
    FDialog.ShowError(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.NoServer));
  end;
end;

class procedure TAtlasIdeUnitSources.Reloaded(ARequest: Integer; const AReport: TAtlasUnitSourcesReport);
begin
  if not FInstalled or (ARequest <> FRequest) or (FDialog = nil) then
  begin
    Exit;
  end;
  if AReport.Project = '' then
  begin
    FDialog.ShowError(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.NoAnswer));
    Exit;
  end;
  FDialog.SetReport(AReport);
end;

class function TAtlasIdeUnitSources.DialogHooks: TAtlasUnitSourcesDialogHooks;
begin
  Result := Default(TAtlasUnitSourcesDialogHooks);
  Result.OpenFolder := FServices.OpenFolder;
  Result.ChangePath := FServices.ChangePath;
  Result.DeleteFile := FServices.DeleteFile;
  Result.Confirm := FServices.Confirm;
end;

class procedure TAtlasIdeUnitSources.ShowDialog(const AProject: string; const AReport: TAtlasUnitSourcesReport);
var
  mHooks: TAtlasUnitSourcesDialogHooks;
begin
  mHooks := DialogHooks;
  mHooks.Reload :=
    procedure(AAll: Boolean)
    begin
      Reload(AProject, AAll);
    end;
  FDialog := TAtlasUnitSourcesDialog.CreateDialog(nil, AProject, AReport, mHooks);
  try
    FDialog.ShowModal;
  finally
    // Antworten auf „Aktualisieren“, die erst nach dem Schließen kommen, fallen weg.
    Inc(FRequest);
    FreeAndNil(FDialog);
    FBusy := False;
  end;
end;

end.
