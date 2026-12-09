unit Atlas.IDE.Build.ErrorInsight.Hosting.Service;

// Vergleich der Error Insight mit dem Compiler (#567) in der IDE:
// - Evaluate (über den Hörer auf beendete Compilerläufe): Endet ein Lauf ohne Fehler (Build des Benutzers oder
//   Hintergrundprüfung nach dem Speichern, #548), liest Atlas die Fehler der Error Insight in den offenen Dateien des
//   Projekts (Dienst Read) und vergleicht sie mit den Meldungen des Compilers (Atlas.Plugin.Build.ErrorInsightCheck).
//   Fehler ohne Gegenstück im Compiler zählt das Statusfeld „Error Insight: 4 unbestätigt“; ein Klick öffnet die Liste.
//   Endet der Lauf mit Fehlern, urteilt Atlas nicht, und das Feld verschwindet.
// - Das Angebot, die eingebaute Error Insight abzuschalten (einmal, mit Begründung): Gibt es zum ersten Mal
//   unbestätigte Fehler, öffnet Atlas den Dialog im Anlass „Angebot“; danach nur noch auf Abruf (Statusfeld, Befehl).
// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): der Dialog; sind die Fehler der Error Insight nicht
//   lesbar, bleibt das Angebot mit der Erklärung, was Atlas stattdessen zeigt.
// - Dienste (Lesen, Springen, Statusfeld, Schalter) reicht die Shell als TAtlasErrorInsightServices herein und nimmt
//   sie beim Abmelden zurück (Regel 3). Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Insight,
  Atlas.IDE.Build.ErrorInsight.Contract;

type
  TAtlasIdeErrorInsight = class
  private class var
    FServices: TAtlasErrorInsightServices;
    FInstalled: Boolean;
    FBusy: Boolean;
    FDropAfterClose: Boolean;
    /// <summary>Unbestätigte Fehler nach dem letzten Lauf ohne Fehler; nil sonst.</summary>
    FUnconfirmed: TArray<TAtlasInsightError>;
    /// <summary>Hat Atlas beim letzten Lauf ohne Fehler versucht, die Fehler der Error Insight zu lesen, und es ging
    /// nicht?</summary>
    FUnreadable: Boolean;
    class procedure Clear; static;
    class procedure ShowStatus; static;
    class procedure OpenDialog(AMode: TAtlasInsightMode); static;
  public
    class procedure Install(const AServices: TAtlasErrorInsightServices); static;
    class procedure Uninstall; static;
    class function Installed: Boolean; static;
    /// <summary>Senke für den Hörer auf beendete Compilerläufe: reiht die Auswertung in den Hauptthread ein, denn die
    /// IDE kompiliert beim Lesen der Error Insight und der Lauf soll erst zu Ende sein. Aufruf mit ().</summary>
    class function Sink: TAtlasInsightFinishedSink; static;
    /// <summary>Ein Compilerlauf ist beendet (Ergebnis des Compilers in ASucceeded).</summary>
    class procedure Evaluate(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean); static;
    /// <summary>Einstellung geändert: Feld neu setzen bzw. entfernen.</summary>
    class procedure SettingsChanged; static;
    /// <summary>Dialog zeigen (Befehl, Klick auf das Statusfeld).</summary>
    class procedure Execute; static;
    /// <summary>Zahl der unbestätigten Fehler nach dem letzten Lauf.</summary>
    class function UnconfirmedCount: Integer; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Build.ErrorInsightCheck,
  Atlas.IDE.Build.ErrorInsight.Hosting.Dialog,
  Atlas.IDE.Build.ErrorInsight.Hosting.Texts;

{ TAtlasIdeErrorInsight }

class procedure TAtlasIdeErrorInsight.Install(const AServices: TAtlasErrorInsightServices);
begin
  FServices := AServices;
  FInstalled := True;
  FDropAfterClose := False;
end;

class procedure TAtlasIdeErrorInsight.Uninstall;
begin
  // Das Feld verschwindet, solange die Dienste noch da sind.
  Clear;
  FInstalled := False;
  FServices := Default(TAtlasErrorInsightServices);
  FDropAfterClose := FBusy;
end;

class function TAtlasIdeErrorInsight.Installed: Boolean;
begin
  Result := FInstalled;
end;

class function TAtlasIdeErrorInsight.UnconfirmedCount: Integer;
begin
  Result := Length(FUnconfirmed);
end;

class procedure TAtlasIdeErrorInsight.ShowStatus;
begin
  if not FInstalled or not Assigned(FServices.ShowStatus) then
  begin
    Exit;
  end;
  if (Length(FUnconfirmed) = 0) or not Assigned(FServices.Enabled) or not FServices.Enabled() then
  begin
    FServices.ShowStatus('', '');
    Exit;
  end;
  FServices.ShowStatus(TAtlasInsightStrings.Fmt(TAtlasInsightTextId.StatusText, [Length(FUnconfirmed)]),
    TAtlasInsightStrings.Fmt(TAtlasInsightTextId.StatusHint, [Length(FUnconfirmed)]));
end;

class procedure TAtlasIdeErrorInsight.Clear;
begin
  FUnconfirmed := nil;
  ShowStatus;
end;

class procedure TAtlasIdeErrorInsight.SettingsChanged;
begin
  if not FInstalled then
  begin
    Exit;
  end;
  if Assigned(FServices.Enabled) and not FServices.Enabled() then
  begin
    FUnconfirmed := nil;
  end;
  ShowStatus;
end;

class function TAtlasIdeErrorInsight.Sink: TAtlasInsightFinishedSink;
begin
  Result :=
    procedure(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean)
    var
      mMessages: TArray<TAtlasCompilerMessage>;
      mProject: TAtlasCompileProject;
      mSucceeded: Boolean;
    begin
      mMessages := AMessages;
      mProject := AProject;
      mSucceeded := ASucceeded;
      TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
        procedure
        begin
          Evaluate(mMessages, mProject, mSucceeded);
        end);
    end;
end;

class procedure TAtlasIdeErrorInsight.Evaluate(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; ASucceeded: Boolean);
var
  mErrors: TArray<TAtlasInsightError>;
  mVerdict: TAtlasInsightVerdict;
begin
  if not FInstalled or FBusy or not Assigned(FServices.Read) or not Assigned(FServices.Enabled) or
    not FServices.Enabled() then
  begin
    Exit;
  end;
  // Ohne erfolgreichen Lauf gibt es nichts zu beurteilen: Der Compiler hat nicht alle Dateien gesehen.
  if not ASucceeded then
  begin
    FUnreadable := False;
    Clear;
    Exit;
  end;
  FUnreadable := not FServices.Read(AProject.FileName, mErrors);
  if FUnreadable then
  begin
    Clear;
    Exit;
  end;
  mVerdict := TAtlasErrorInsightCheck.Compare(mErrors, AMessages, ASucceeded);
  FUnconfirmed := mVerdict.Unconfirmed;
  ShowStatus;
  if (Length(FUnconfirmed) > 0) and Assigned(FServices.Offered) and not FServices.Offered() then
  begin
    // Das Angebot kommt einmal; erst merken, dann zeigen (ein Absturz im Dialog wiederholt es sonst bei jedem Build).
    FServices.MarkOffered;
    OpenDialog(TAtlasInsightMode.Offer);
  end;
end;

class procedure TAtlasIdeErrorInsight.OpenDialog(AMode: TAtlasInsightMode);
var
  mDialog: TAtlasInsightDialog;
  mTarget: TAtlasInsightError;
  mHasJump: Boolean;
begin
  if not FInstalled or FBusy then
  begin
    Exit;
  end;
  mTarget := Default(TAtlasInsightError);
  FBusy := True;
  try
    mDialog := TAtlasInsightDialog.CreateDialog(nil, FUnconfirmed, FServices, AMode);
    try
      mDialog.ShowModal;
      mHasJump := mDialog.HasJump;
      mTarget := mDialog.JumpTarget;
    finally
      mDialog.Free;
    end;
  finally
    FBusy := False;
    if FDropAfterClose then
    begin
      FUnconfirmed := nil;
    end;
  end;
  // Erst nach dem Schließen: Der Editor soll den Fokus bekommen, nicht der Dialog.
  if mHasJump and FInstalled and Assigned(FServices.Jump) then
  begin
    FServices.Jump(mTarget.FileName, mTarget.Line, mTarget.Column);
  end;
end;

class procedure TAtlasIdeErrorInsight.Execute;
var
  mMode: TAtlasInsightMode;
begin
  if not FInstalled or FBusy then
  begin
    Exit;
  end;
  mMode := TAtlasInsightMode.List;
  // Ohne lesbare Fehler der Error Insight bleibt nur das Angebot mit der Erklärung.
  if (Length(FUnconfirmed) = 0) and FUnreadable and Assigned(FServices.InsightOn) and FServices.InsightOn() then
  begin
    mMode := TAtlasInsightMode.Unreadable;
  end;
  OpenDialog(mMode);
end;

end.
