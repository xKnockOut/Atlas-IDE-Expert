/// <summary>Vergleich der Error Insight mit dem Compiler in der IDE: Statusfeld mit den unbestätigten Fehlern und Liste
/// auf Klick.</summary>
/// <remarks>
/// Vergleich der Error Insight mit dem Compiler (#567) in der IDE:
/// - Evaluate (über den Hörer auf beendete Compilerläufe): Endet ein Lauf ohne Fehler (Build des Benutzers oder
///   Hintergrundprüfung nach dem Speichern, #548), liest Atlas die Fehler der Error Insight in den offenen Dateien des
///   Projekts (Dienst Read) und vergleicht sie mit den Meldungen des Compilers
///   (Atlas.IDE.Build.ErrorInsight.Hosting.Check). Fehler ohne Gegenstück im Compiler zählt das Statusfeld „Error
///   Insight: 4 unbestätigt“; ein Klick öffnet die Liste. Endet der Lauf mit Fehlern, urteilt Atlas nicht, und das Feld
///   verschwindet.
/// - Das Angebot, die eingebaute Error Insight abzuschalten (einmal, mit Begründung): Gibt es zum ersten Mal
///   unbestätigte Fehler, öffnet Atlas den Dialog im Anlass „Angebot“; danach nur noch auf Abruf (Statusfeld, Befehl).
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): der Dialog; sind die Fehler der Error Insight nicht
///   lesbar, bleibt das Angebot mit der Erklärung, was Atlas stattdessen zeigt.
/// - Dienste (Lesen, Springen, Statusfeld, Schalter) reicht die Shell als TAtlasErrorInsightServices herein und nimmt
///   sie beim Abmelden zurück (Regel 3). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.ErrorInsight.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.ErrorInsight.Contract.Verdict,
  Atlas.IDE.Build.ErrorInsight.Contract;

type
  /// <summary>Vergleich der Error Insight mit dem Compiler: Befehl, Ende eines Compilerlaufs, Einstellung.</summary>
  IAtlasErrorInsightService = interface(IAtlasDialogCommand)
    ['{8C5D21E7-4F0B-4936-9E6A-B7D40A1C83F5}']
    /// <summary>Ein Compilerlauf ist beendet (Ergebnis des Compilers in ASucceeded).</summary>
    procedure Evaluate(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean);
    /// <summary>Einstellung geändert: Feld neu setzen bzw. entfernen.</summary>
    procedure SettingsChanged;
  end;

  /// <summary>Umsetzung mit den Diensten der Shell; gilt von Create bis Close.</summary>
  TAtlasErrorInsightService = class(TAtlasDialogFlow, IAtlasErrorInsightService)
  private
    FServices: TAtlasErrorInsightServices;
    /// <summary>Unbestätigte Fehler nach dem letzten Lauf ohne Fehler; nil sonst.</summary>
    FUnconfirmed: TArray<TAtlasInsightError>;
    /// <summary>Hat Atlas beim letzten Lauf ohne Fehler versucht, die Fehler der Error Insight zu lesen, und es ging
    /// nicht?</summary>
    FUnreadable: Boolean;
    /// <summary>Vergisst die unbestätigten Fehler und blendet das Statusfeld aus.</summary>
    procedure Clear;
    /// <summary>Zeigt die Zahl der unbestätigten Fehler im Statusfeld; ohne Fehler oder ausgeschaltet leert es das
    /// Feld.</summary>
    procedure ShowStatus;
    /// <summary>Zeigt den Dialog im Anlass AMode und springt danach zur gewählten Stelle.</summary>
    procedure OpenDialog(AMode: TAtlasInsightMode);
  protected
    /// <inheritdoc/>
    procedure Forget; override;
  public
    /// <summary>Dienst mit den Diensten AServices der Shell.</summary>
    constructor Create(const AServices: TAtlasErrorInsightServices);
    /// <inheritdoc/>
    procedure Evaluate(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean);
    /// <inheritdoc/>
    procedure SettingsChanged;
    /// <summary>Dialog zeigen (Befehl, Klick auf das Statusfeld).</summary>
    procedure Execute;
    /// <summary>Zahl der unbestätigten Fehler nach dem letzten Lauf.</summary>
    function UnconfirmedCount: Integer;
  end;

implementation

uses
  Atlas.IDE.Build.ErrorInsight.Hosting.Check,
  Atlas.IDE.Build.ErrorInsight.Hosting.Dialog,
  Atlas.IDE.Build.ErrorInsight.Hosting.Texts;

{ TAtlasErrorInsightService }

constructor TAtlasErrorInsightService.Create(const AServices: TAtlasErrorInsightServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TAtlasErrorInsightService.Forget;
begin
  // Das Feld verschwindet, solange die Dienste noch da sind.
  Clear;
  FServices := Default(TAtlasErrorInsightServices);
end;

function TAtlasErrorInsightService.UnconfirmedCount: Integer;
begin
  Result := Length(FUnconfirmed);
end;

procedure TAtlasErrorInsightService.ShowStatus;
begin
  if not Assigned(FServices.ShowStatus) then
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

procedure TAtlasErrorInsightService.Clear;
begin
  FUnconfirmed := nil;
  ShowStatus;
end;

procedure TAtlasErrorInsightService.SettingsChanged;
begin
  if Closed then
  begin
    Exit;
  end;
  if Assigned(FServices.Enabled) and not FServices.Enabled() then
  begin
    FUnconfirmed := nil;
  end;
  ShowStatus;
end;

procedure TAtlasErrorInsightService.Evaluate(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; ASucceeded: Boolean);
var
  mErrors: TArray<TAtlasInsightError>;
  mVerdict: TAtlasInsightVerdict;
begin
  if not Ready or not Assigned(FServices.Read) or not Assigned(FServices.Enabled) or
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
    FServices.MarkOffered();
    OpenDialog(TAtlasInsightMode.Offer);
  end;
end;

procedure TAtlasErrorInsightService.OpenDialog(AMode: TAtlasInsightMode);
var
  mKeep: IInterface;
  mDialog: TAtlasInsightDialog;
  mTarget: TAtlasInsightError;
  mHasJump: Boolean;
begin
  if not Ready then
  begin
    Exit;
  end;
  // Meldet sich das Modul ab, solange der Dialog offen ist, lebt das Objekt bis zum Ende dieser Methode.
  mKeep := Self;
  mTarget := Default(TAtlasInsightError);
  Busy := True;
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
    Busy := False;
  end;
  // Erst nach dem Schließen: Der Editor soll den Fokus bekommen, nicht der Dialog.
  if mHasJump and Assigned(FServices.Jump) then
  begin
    FServices.Jump(mTarget.FileName, mTarget.Line, mTarget.Column);
  end;
end;

procedure TAtlasErrorInsightService.Execute;
var
  mMode: TAtlasInsightMode;
begin
  if not Ready then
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
