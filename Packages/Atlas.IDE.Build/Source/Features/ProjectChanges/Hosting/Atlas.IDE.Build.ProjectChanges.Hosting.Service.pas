/// <summary>„Projektänderungen anzeigen …“ in der IDE: Stand davor holen, Änderungen vom Server bilden lassen und im
/// Dialog zeigen.</summary>
/// <remarks>
/// „Projektänderungen anzeigen …“ (#561) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): die aktive Projektdatei bestimmen, den Stand davor
///   holen (letzter Commit, sonst Stand beim Öffnen), den Server über atlas.server.projectChanges im Hintergrund die
///   Änderungen bilden lassen und danach den modalen Dialog (Atlas.IDE.Build.ProjectChanges.Hosting.Dialog) zeigen.
/// - „Rückgängig“ im Dialog geht über den Dienst Undo der Shell (Projektoptionen der IDE).
/// - Eine Antwort nach dem Abmelden oder einer neueren Anfrage fällt weg.
/// - Dienste (Befehl im Hintergrund, aktives Projekt, Stand davor, Rückgängig, Meldungen) reicht die Shell als
///   TAtlasProjectChangesServices herein und nimmt sie beim Abmelden zurück (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.ProjectChanges.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.ProjectChanges.Contract;

type
  TAtlasIdeProjectChanges = class
  private class var
    FServices: TAtlasProjectChangesServices;
    FInstalled: Boolean;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Ein Aufruf vom Holen bis zum Schließen; ein zweiter solange tut nichts.</summary>
    FBusy: Boolean;
  private
    /// <summary>Übernimmt den Stand davor zur Anfrage ARequest, wenn sie noch gilt, und fragt den Server nach den
    /// Änderungen.</summary>
    class procedure BaselineArrived(ARequest: Integer; const AProject: string;
      const ABaseline: TAtlasProjectBaseline); static;
    /// <summary>Übernimmt die Antwort zur Anfrage ARequest, wenn sie noch gilt, und zeigt den Dialog danach im
    /// Hauptthread.</summary>
    class procedure AnswerArrived(ARequest: Integer; const AProject: string; ASource: TAtlasProjectBaselineSource;
      const AAnswer: string); static;
    /// <summary>Zeigt den modalen Dialog mit den Änderungen ASet; „Rückgängig“ geht über den Dienst Undo.</summary>
    class procedure ShowDialog(const AProject: string; ASource: TAtlasProjectBaselineSource;
      const ASet: TAtlasProjectChangeSet); static;
    /// <summary>Beendet den Lauf und meldet AText.</summary>
    class procedure Finish(const AText: string); static;
  public
    /// <summary>Übernimmt die Dienste AServices.</summary>
    class procedure Install(const AServices: TAtlasProjectChangesServices); static;
    /// <summary>Vergisst die Dienste; offene Antworten bleiben wirkungslos.</summary>
    class procedure Uninstall; static;
    /// <summary>Änderungen der aktiven Projektdatei holen und den Dialog zeigen.</summary>
    class procedure Execute; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Build.ProjectChanges.Hosting.Dialog,
  Atlas.IDE.Build.ProjectChanges.Hosting.Texts;

const
  cCommand = 'atlas.server.projectChanges';
  /// <summary>Der Server wertet zwei Stände einer Projektdatei aus; das geht schnell. Die Grenze gilt nur einer
  /// hängenden Verbindung.</summary>
  cTimeoutMs = 30000;

{ TAtlasIdeProjectChanges }

class procedure TAtlasIdeProjectChanges.Install(const AServices: TAtlasProjectChangesServices);
begin
  FServices := AServices;
  FInstalled := True;
  FBusy := False;
end;

class procedure TAtlasIdeProjectChanges.Uninstall;
begin
  FInstalled := False;
  FServices := Default(TAtlasProjectChangesServices);
  // Spätere Antworten gehören keinem Aufruf mehr.
  Inc(FRequest);
  FBusy := False;
end;

class procedure TAtlasIdeProjectChanges.Finish(const AText: string);
begin
  FBusy := False;
  // Ohne Meldungsansicht (Abbau läuft: Uninstall leert die Dienste) bleibt die Meldung still.
  if Assigned(FServices.Message) then
  begin
    FServices.Message(AText);
  end;
end;

class procedure TAtlasIdeProjectChanges.Execute;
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
  if (mProject = '') or not Assigned(FServices.Baseline) then
  begin
    Finish(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.NoProject));
    Exit;
  end;
  Inc(FRequest);
  mRequest := FRequest;
  FBusy := True;
  FServices.Baseline(mProject,
    procedure(ABaseline: TAtlasProjectBaseline)
    begin
      BaselineArrived(mRequest, mProject, ABaseline);
    end);
end;

class procedure TAtlasIdeProjectChanges.BaselineArrived(ARequest: Integer; const AProject: string;
  const ABaseline: TAtlasProjectBaseline);
var
  mSource: TAtlasProjectBaselineSource;
begin
  if not FInstalled or (ARequest <> FRequest) then
  begin
    Exit;
  end;
  if not ABaseline.Found then
  begin
    Finish(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.NoBaseline));
    Exit;
  end;
  mSource := ABaseline.Source;
  if not (Assigned(FServices.Run) and Assigned(FServices.Logic.Arguments) and Assigned(FServices.Logic.Read) and
    FServices.Run(cCommand, FServices.Logic.Arguments(AProject, ABaseline.Text), cTimeoutMs,
      procedure(AAnswer: string)
      begin
        AnswerArrived(ARequest, AProject, mSource, AAnswer);
      end)) then
  begin
    Finish(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.NoServer));
  end;
end;

class procedure TAtlasIdeProjectChanges.AnswerArrived(ARequest: Integer; const AProject: string;
  ASource: TAtlasProjectBaselineSource; const AAnswer: string);
var
  mSet: TAtlasProjectChangeSet;
begin
  if not FInstalled or (ARequest <> FRequest) then
  begin
    Exit;
  end;
  if not FServices.Logic.Read(AAnswer, mSet) then
  begin
    Finish(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.NoAnswer));
    Exit;
  end;
  // Modal erst nach der Antwort: nicht im Rückruf des Servers selbst.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if FInstalled and (ARequest = FRequest) then
      begin
        ShowDialog(AProject, ASource, mSet);
      end
      else
      begin
        FBusy := False;
      end;
    end);
end;

class procedure TAtlasIdeProjectChanges.ShowDialog(const AProject: string; ASource: TAtlasProjectBaselineSource;
  const ASet: TAtlasProjectChangeSet);
var
  mDialog: TAtlasProjectChangesDialog;
  mUnsaved: Boolean;
begin
  mUnsaved := Assigned(FServices.Modified) and FServices.Modified(AProject);
  mDialog := TAtlasProjectChangesDialog.CreateDialog(nil, ExtractFileName(AProject), ASource, ASet, mUnsaved);
  try
    mDialog.OnUndo :=
      function(const AChange: TAtlasProjectChange): TAtlasProjectUndoOutcome
      begin
        Result := TAtlasProjectUndoOutcome.Unavailable;
        if FInstalled and Assigned(FServices.Undo) then
        begin
          Result := FServices.Undo(AProject, AChange);
        end;
      end;
    mDialog.ShowModal;
  finally
    mDialog.Free;
    FBusy := False;
  end;
end;

end.
