/// <summary>„Projektänderungen anzeigen …“ in der IDE: Stand davor holen, Änderungen vom Server bilden lassen und im
/// Dialog zeigen.</summary>
/// <remarks>
/// „Projektänderungen anzeigen …“ (#561) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): die aktive Projektdatei bestimmen, den Stand davor
///   holen (letzter Commit, sonst Stand beim Öffnen), den Server über atlas.server.projectChanges im Hintergrund die
///   Änderungen bilden lassen und danach den modalen Dialog (Atlas.IDE.Build.ProjectChanges.Hosting.Dialog) zeigen.
/// - „Rückgängig“ im Dialog geht über den Dienst Undo (Projektoptionen der IDE).
/// - Eine Antwort nach dem Abmelden oder einer neueren Anfrage fällt weg.
/// - Dienste (Befehl im Hintergrund, aktives Projekt, Stand davor, Rückgängig, Meldungen) reicht die Shell als
///   TAtlasProjectChangesServices herein und gibt den Dienst beim Abmelden frei (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.ProjectChanges.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.IDE.Build.ProjectChanges.Contract;

type
  /// <summary>Umsetzung mit den Diensten der Shell; gilt von Create bis Close.</summary>
  TAtlasProjectChangesService = class(TAtlasDialogFlow, IAtlasDialogCommand)
  private
    FServices: TAtlasProjectChangesServices;
    /// <summary>Übernimmt den Stand davor zur noch gültigen Anfrage ARequest, und fragt den Server nach den
    /// Änderungen.</summary>
    procedure BaselineArrived(ARequest: Integer; const AProject: string;
      const ABaseline: TAtlasProjectBaseline);
    /// <summary>Übernimmt die Antwort zur noch gültigen Anfrage ARequest, und zeigt den Dialog danach im
    /// Hauptthread.</summary>
    procedure AnswerArrived(ARequest: Integer; const AProject: string; ASource: TAtlasProjectBaselineSource;
      const AAnswer: string);
    /// <summary>Zeigt den modalen Dialog mit den Änderungen ASet; „Rückgängig“ geht über den Dienst Undo.</summary>
    procedure ShowDialog(const AProject: string; ASource: TAtlasProjectBaselineSource;
      const ASet: TAtlasProjectChangeSet);
    /// <summary>Beendet den Lauf und meldet AText.</summary>
    procedure Finish(const AText: string);
  protected
    /// <inheritdoc/>
    procedure Forget; override;
  public
    /// <summary>Dienst mit den Diensten AServices der Shell.</summary>
    constructor Create(const AServices: TAtlasProjectChangesServices);
    /// <summary>Änderungen der aktiven Projektdatei holen und den Dialog zeigen.</summary>
    procedure Execute;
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

{ TAtlasProjectChangesService }

constructor TAtlasProjectChangesService.Create(const AServices: TAtlasProjectChangesServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TAtlasProjectChangesService.Forget;
begin
  FServices := Default(TAtlasProjectChangesServices);
end;

procedure TAtlasProjectChangesService.Finish(const AText: string);
begin
  Busy := False;
  // Ohne Meldungsansicht (Abbau läuft: Close leert die Dienste) bleibt die Meldung still.
  if Assigned(FServices.Message) then
  begin
    FServices.Message(AText);
  end;
end;

procedure TAtlasProjectChangesService.Execute;
var
  mSelf: IAtlasDialogFlow;
  mProject: string;
  mRequest: Integer;
begin
  if not Ready then
  begin
    Exit;
  end;
  mProject := '';
  if Assigned(FServices.Project) then
  begin
    mProject := FServices.Project();
  end;
  if (mProject = '') or (FServices.Baselines = nil) then
  begin
    Finish(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.NoProject));
    Exit;
  end;
  mRequest := NewRequest;
  mSelf := Self;
  Busy := True;
  FServices.Baselines.Load(mProject,
    procedure(ABaseline: TAtlasProjectBaseline)
    begin
      if mSelf.IsCurrent(mRequest) then
      begin
        BaselineArrived(mRequest, mProject, ABaseline);
      end;
    end);
end;

procedure TAtlasProjectChangesService.BaselineArrived(ARequest: Integer; const AProject: string;
  const ABaseline: TAtlasProjectBaseline);
var
  mSelf: IAtlasDialogFlow;
  mSource: TAtlasProjectBaselineSource;
begin
  if not ABaseline.Found then
  begin
    Finish(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.NoBaseline));
    Exit;
  end;
  mSource := ABaseline.Source;
  mSelf := Self;
  if not (Assigned(FServices.Run) and (FServices.Logic <> nil) and
    FServices.Run(cCommand, FServices.Logic.Arguments(AProject, ABaseline.Text), cTimeoutMs,
      procedure(AAnswer: string)
      begin
        if mSelf.IsCurrent(ARequest) then
        begin
          AnswerArrived(ARequest, AProject, mSource, AAnswer);
        end;
      end)) then
  begin
    Finish(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.NoServer));
  end;
end;

procedure TAtlasProjectChangesService.AnswerArrived(ARequest: Integer; const AProject: string;
  ASource: TAtlasProjectBaselineSource; const AAnswer: string);
var
  mSelf: IAtlasDialogFlow;
  mSet: TAtlasProjectChangeSet;
begin
  if not FServices.Logic.Read(AAnswer, mSet) then
  begin
    Finish(TAtlasProjectChangesStrings.Text(TAtlasProjectChangesTextId.NoAnswer));
    Exit;
  end;
  // Modal erst nach der Antwort: nicht im Rückruf des Servers selbst.
  mSelf := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if mSelf.Take(ARequest) then
      begin
        ShowDialog(AProject, ASource, mSet);
      end;
    end);
end;

procedure TAtlasProjectChangesService.ShowDialog(const AProject: string; ASource: TAtlasProjectBaselineSource;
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
        if FServices.Undo <> nil then
        begin
          Result := FServices.Undo.Undo(AProject, AChange);
        end;
      end;
    mDialog.ShowModal;
  finally
    mDialog.Free;
    Busy := False;
  end;
end;

end.
