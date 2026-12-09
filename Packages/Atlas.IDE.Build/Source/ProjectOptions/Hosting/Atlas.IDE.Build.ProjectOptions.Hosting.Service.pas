unit Atlas.IDE.Build.ProjectOptions.Hosting.Service;

// „Projektoptionen vergleichen …“ (#525) in der IDE:
// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): die Projekte der Gruppe bestimmen, die Tabelle des
//   aktiven Projekts über atlas.server.projectOptions im Hintergrund holen, danach der modale Dialog
//   (Atlas.IDE.Build.ProjectOptions.Hosting.Dialog).
// - Wechselt der Benutzer Projekt oder Basisspalte, holt der Dialog die Tabelle neu; eine ältere Antwort nach einer
//   neueren Anfrage fällt weg, ebenso jede Antwort nach dem Schließen.
// - Dienste (Befehl im Hintergrund, Projekte der Gruppe, Meldungen) reicht die Shell als
//   TAtlasProjectOptionsServices herein und nimmt sie beim Abmelden zurück (Regel 3).
// Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.ProjectOptions.Contract;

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
  private
    class procedure Message(const AText: string); static;
    class function Run(const AProjects: TArray<string>; AWithBase: Boolean; const ADone: TProc<string>): Boolean;
      static;
    class procedure FirstArrived(ARequest: Integer; const AProjects: TArray<string>; const AAnswer: string); static;
    class procedure ShowDialog(const AProjects: TArray<string>; const AView: TAtlasProjectOptionsView); static;
    class procedure Load(const AProjects: TArray<string>; AWithBase: Boolean); static;
    class procedure LoadArrived(ARequest: Integer; const AAnswer: string); static;
  public
    class procedure Install(const AServices: TAtlasProjectOptionsServices); static;
    class procedure Uninstall; static;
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

class procedure TAtlasIdeProjectOptions.ShowDialog(const AProjects: TArray<string>;
  const AView: TAtlasProjectOptionsView);
var
  mDialog: TAtlasProjectOptionsDialog;
  mLoad: TAtlasProjectOptionsLoad;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, AProjects, AView);
  try
    mLoad := Load;
    mDialog.OnLoad := mLoad;
    FDialog := mDialog;
    try
      mDialog.ShowModal;
    finally
      // Antworten, die später kommen, finden keinen Dialog mehr.
      FDialog := nil;
      Inc(FRequest);
    end;
  finally
    mDialog.Free;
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
