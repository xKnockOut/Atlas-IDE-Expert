/// <summary>„Bedingte Symbole …“ in der IDE: Bericht vom Server im Hintergrund holen und im modalen Dialog
/// zeigen.</summary>
/// <remarks>
/// „Bedingte Symbole …“ (#572) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): die aktive Projektdatei bestimmen, den Server über
///   atlas.server.conditionalSymbols im Hintergrund den Bericht bilden lassen und danach den modalen Dialog
///   (Atlas.IDE.Build.ConditionalSymbols.Hosting.Dialog) zeigen.
/// - „Aktualisieren“ im Dialog holt den Bericht neu und setzt ihn in den offenen Dialog; ein Aufruf nach dem Schließen
///   oder eine neuere Anfrage macht eine Antwort wirkungslos.
/// - Den Sprung zu einer Stelle reicht die Shell als TAtlasConditionalServices herein; die Shell nimmt ihn beim
///   Abmelden zurück (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.ConditionalSymbols.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.ConditionalSymbols.Contract,
  Atlas.IDE.Build.ConditionalSymbols.Hosting.Texts,
  Atlas.IDE.Build.ConditionalSymbols.Hosting.Dialog;

type
  TAtlasIdeConditionalSymbols = class
  private class var
    FServices: TAtlasConditionalServices;
    FInstalled: Boolean;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Ein Aufruf vom Holen bis zum Schließen; ein zweiter solange tut nichts.</summary>
    FBusy: Boolean;
    /// <summary>Der offene Dialog; nil außerhalb von ShowDialog.</summary>
    FDialog: TAtlasConditionalDialog;
  private
    /// <summary>Beendet die Anfrage und meldet den Grund AReason.</summary>
    class procedure Fail(AReason: TAtlasConditionalTextId); static;
    /// <summary>Fragt den Server nach dem Bericht für AProject; ADone erhält ihn. False, wenn ein Dienst fehlt oder der
    /// Befehl nicht startet.</summary>
    class function Fetch(const AProject: string; const ADone: TProc<TAtlasConditionalReport>): Boolean; static;
    /// <summary>Übernimmt den Bericht zur Anfrage ARequest, wenn sie noch gilt: Fehler melden oder den Dialog
    /// zeigen.</summary>
    class procedure ReportArrived(ARequest: Integer; const AProject: string;
      const AReport: TAtlasConditionalReport); static;
    /// <summary>Zeigt den modalen Dialog mit dem Bericht AReport.</summary>
    class procedure ShowDialog(const AProject: string; const AReport: TAtlasConditionalReport); static;
    /// <summary>Holt den Bericht für AProject neu und setzt ihn in den offenen Dialog.</summary>
    class procedure Reload(const AProject: string); static;
    /// <summary>Setzt den neuen Bericht der Anfrage ARequest in den offenen Dialog; eine unlesbare Antwort (leerer
    /// Bericht) zeigt er als Fehler.</summary>
    class procedure Reloaded(ARequest: Integer; const AReport: TAtlasConditionalReport); static;
  public
    /// <summary>Übernimmt die Dienste AServices.</summary>
    class procedure Install(const AServices: TAtlasConditionalServices); static;
    /// <summary>Vergisst die Dienste; offene Antworten bleiben wirkungslos.</summary>
    class procedure Uninstall; static;
    /// <summary>Bericht des aktiven Projekts holen und den Dialog zeigen.</summary>
    class procedure Execute; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread;

const
  cCommand = 'atlas.server.conditionalSymbols';
  /// <summary>Wartezeit auf die Antwort: Der Server liest alle Dateien des Projekts; die Grenze gilt nur einer
  /// hängenden Verbindung.</summary>
  cTimeoutMs = 120000;

{ TAtlasIdeConditionalSymbols }

class procedure TAtlasIdeConditionalSymbols.Install(const AServices: TAtlasConditionalServices);
begin
  FServices := AServices;
  FInstalled := True;
  FBusy := False;
end;

class procedure TAtlasIdeConditionalSymbols.Uninstall;
begin
  FInstalled := False;
  FServices := Default(TAtlasConditionalServices);
  // Spätere Antworten gehören keinem Aufruf mehr.
  Inc(FRequest);
  FBusy := False;
  FDialog := nil;
end;

class procedure TAtlasIdeConditionalSymbols.Fail(AReason: TAtlasConditionalTextId);
begin
  FBusy := False;
  // Ohne Meldungsansicht (Abbau läuft: Uninstall leert die Dienste) bleibt die Meldung still.
  if Assigned(FServices.Message) then
  begin
    FServices.Message(TAtlasConditionalStrings.Text(AReason));
  end;
end;

class function TAtlasIdeConditionalSymbols.Fetch(const AProject: string;
  const ADone: TProc<TAtlasConditionalReport>): Boolean;
var
  mLogic: IAtlasConditionalLogic;
begin
  // Für den Rückruf festhalten: Kommt die Antwort erst nach Uninstall, sind die Dienste schon leer.
  mLogic := FServices.Logic;
  Result := Assigned(FServices.Run) and (mLogic <> nil) and
    FServices.Run(cCommand, mLogic.Arguments(AProject), cTimeoutMs,
      procedure(AAnswer: string)
      var
        mReport: TAtlasConditionalReport;
      begin
        // Eine unlesbare Antwort kommt als leerer Bericht ohne Projekt.
        if not mLogic.Read(AAnswer, mReport) then
        begin
          mReport := Default(TAtlasConditionalReport);
        end;
        ADone(mReport);
      end);
end;

class procedure TAtlasIdeConditionalSymbols.Execute;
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
    Fail(TAtlasConditionalTextId.NoProject);
    Exit;
  end;
  Inc(FRequest);
  mRequest := FRequest;
  FBusy := True;
  if not Fetch(mProject,
    procedure(AReport: TAtlasConditionalReport)
    begin
      ReportArrived(mRequest, mProject, AReport);
    end) then
  begin
    Fail(TAtlasConditionalTextId.NoServer);
  end;
end;

class procedure TAtlasIdeConditionalSymbols.ReportArrived(ARequest: Integer; const AProject: string;
  const AReport: TAtlasConditionalReport);
begin
  if not FInstalled or (ARequest <> FRequest) then
  begin
    Exit;
  end;
  if AReport.Project = '' then
  begin
    Fail(TAtlasConditionalTextId.NoAnswer);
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

class procedure TAtlasIdeConditionalSymbols.Reload(const AProject: string);
var
  mRequest: Integer;
begin
  Inc(FRequest);
  mRequest := FRequest;
  if not Fetch(AProject,
    procedure(AReport: TAtlasConditionalReport)
    begin
      Reloaded(mRequest, AReport);
    end) and (FDialog <> nil) then
  begin
    FDialog.ShowError(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.NoServer));
  end;
end;

class procedure TAtlasIdeConditionalSymbols.Reloaded(ARequest: Integer; const AReport: TAtlasConditionalReport);
begin
  if not FInstalled or (ARequest <> FRequest) or (FDialog = nil) then
  begin
    Exit;
  end;
  if AReport.Project = '' then
  begin
    FDialog.ShowError(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.NoAnswer));
    Exit;
  end;
  FDialog.SetReport(AReport);
end;

class procedure TAtlasIdeConditionalSymbols.ShowDialog(const AProject: string; const AReport: TAtlasConditionalReport);
var
  mHooks: TAtlasConditionalDialogHooks;
begin
  mHooks := Default(TAtlasConditionalDialogHooks);
  mHooks.Open := FServices.Open;
  mHooks.Reload :=
    procedure
    begin
      Reload(AProject);
    end;
  FDialog := TAtlasConditionalDialog.CreateDialog(nil, AProject, AReport, mHooks);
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
