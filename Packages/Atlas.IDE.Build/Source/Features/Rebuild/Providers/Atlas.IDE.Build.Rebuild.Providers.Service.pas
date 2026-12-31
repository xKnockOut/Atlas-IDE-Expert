/// <summary>Sauberer Neubau, wenn der Make nicht reicht, ohne VCL und Open Tools API: Befund des Servers, Rückfrage und
/// Löschen der betroffenen .dcu.</summary>
/// <remarks>
/// Sauberer Neubau, wenn der Make der IDE nicht reicht (#569), ohne VCL und Open Tools API. Der Make übersetzt nur
/// Units, deren Quelltext neuer ist als die .dcu; nach einem Branch-Wechsel, einem Zurücksetzen oder geänderten
/// Projektoptionen liefert er irreführende Fehler oder altes Programm. Der Server vergleicht den Inhalt aller Dateien
/// und die Projektoptionen mit dem Stand des letzten erfolgreichen Builds (Befehl atlas.server.buildFingerprint) und
/// sagt, was neu zu übersetzen ist: die geänderten Units samt ihren Abhängigen, bei geänderten Optionen alles.
/// - Poll fragt den Server (asynchron) und merkt sich den Befund je Projekt, Konfiguration und Plattform; der Compile
///   wartet nie darauf.
/// - CancelCompile (vor einem Make des Benutzers; „Erzeugen“ übersetzt ohnehin alles und wird nie angehalten): Mit
///   Befund und build.autoRebuild = always löscht der Dienst die .dcu sofort (vor dem Compile; der Make übersetzt sie
///   neu) und meldet es; bei ask bricht er den Compile ab, fragt nach dem Abbruch (kein Dialog im Compile-Ereignis)
///   einmal mit Grund und startet nach „Ja“ einen Make. „Nein“ merkt sich der Dienst für diesen Befund. Ohne Befund
///   fragt er den Server für den nächsten Build.
/// - Finished: Nach einem erfolgreichen Build speichert der Server den Stand als neuen Fingerabdruck.
/// Gelöscht werden nur .dcu-Dateien in den Ausgabeordnern des Projekts, und nur solche, zu denen es Quelltext gibt
/// (F-12): Beim Umfang „alles“ nennt der Server die Units mit Quelltext (sourceUnits); .dcu ohne Quelltext (nur als
/// DCU gelieferte Komponenten) ließen sich nicht neu übersetzen. Schickt ein älterer Server keine Liste, löscht der
/// Dienst nichts und meldet es einmal je Befund. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Rebuild.Providers.Service;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Rebuild.Contract,
  Atlas.IDE.Build.Rebuild.Internals.Advice;

type
  /// <summary>Ablauf des sauberen Neubaus: Befunde und Ablehnungen je Projekt, Konfiguration und Plattform.</summary>
  TAtlasRebuildService = class(TInterfacedObject, IAtlasRebuild)
  private
    FServices: TAtlasRebuildServices;
    FAdvice: TDictionary<string, TAtlasRebuildAdvice>;
    FDeclined: TDictionary<string, string>;
    FAsking: TDictionary<string, Boolean>;
    FChecking: TDictionary<string, Boolean>;
    /// <summary>Eingestellter Modus; ohne Dienst „nie“.</summary>
    function Mode: TAtlasRebuildMode;
    /// <summary>Kommt AProject in Frage (Make oder Build des Benutzers, nicht im Hintergrund, Modus nicht
    /// „nie“)?</summary>
    function Eligible(const AProject: TAtlasCompileProject): Boolean;
    /// <summary>Schickt atlas.server.buildFingerprint für AProject; mit AStore merkt der Server den Stand als
    /// Grundlage. ADone erhält die Antwort, '' wenn sie nicht startet.</summary>
    procedure Send(const AProject: TAtlasCompileProject; AStore: Boolean; const ADone: TProc<string>);
    /// <summary>Merkt den Befund aus AAnswer für den Schlüssel AKey; ohne Änderungen fällt er weg.</summary>
    procedure Answered(const AKey, AAnswer: string);
    /// <summary>Löscht die .dcu laut AAdvice; Zahl der gelöschten Dateien.</summary>
    function Apply(const AProject: TAtlasCompileProject; const AAdvice: TAtlasRebuildAdvice): Integer;
    /// <summary>Löscht die .dcu laut AAdvice und meldet die Zahl mit dem Grund.</summary>
    procedure ApplyAndReport(const AProject: TAtlasCompileProject; const AAdvice: TAtlasRebuildAdvice);
    /// <summary>Stellt die Rückfrage verzögert im Hauptthread; ohne Dienst Defer sofort.</summary>
    procedure AskLater(const AProject: TAtlasCompileProject; const AKey: string);
    /// <summary>Fragt, ob neu gebaut werden soll; Ja löscht die .dcu und startet den Build, Nein merkt den Stand als
    /// abgelehnt.</summary>
    procedure Ask(const AProject: TAtlasCompileProject; const AKey: string);
  public
    /// <summary>Merkt die Dienste und legt die Merklisten an.</summary>
    constructor Create(const AServices: TAtlasRebuildServices);
    destructor Destroy; override;
    /// <summary>Schlüssel von Projekt, Konfiguration und Plattform.</summary>
    class function KeyOf(const AProject: TAtlasCompileProject): string; static;
    /// <summary>Modus zum Wert AText der Einstellung build.autoRebuild; ein unbekannter Wert fragt nach.</summary>
    class function ModeOf(const AText: string): TAtlasRebuildMode; static;
    /// <inheritdoc/>
    procedure Poll(const AProject: TAtlasCompileProject);
    /// <inheritdoc/>
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
    /// <inheritdoc/>
    procedure CompileCancelled(const AProject: TAtlasCompileProject);
    /// <inheritdoc/>
    procedure Finished(const AProject: TAtlasCompileProject; ASucceeded: Boolean);
    /// <summary>Befund liegt vor (Tests).</summary>
    [TestSeam]
    function HasAdvice(const AProject: TAtlasCompileProject): Boolean;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Settings.Exchange,
  Atlas.IDE.Build.Rebuild.Internals.Texts;

{ TAtlasRebuildService }

constructor TAtlasRebuildService.Create(const AServices: TAtlasRebuildServices);
begin
  inherited Create;
  FServices := AServices;
  if not Assigned(FServices.Message) then
  begin
    FServices.Message :=
      procedure(AText: string)
      begin
      end;
  end;
  FAdvice := TDictionary<string, TAtlasRebuildAdvice>.Create;
  FDeclined := TDictionary<string, string>.Create;
  FAsking := TDictionary<string, Boolean>.Create;
  FChecking := TDictionary<string, Boolean>.Create;
end;

destructor TAtlasRebuildService.Destroy;
begin
  FChecking.Free;
  FAsking.Free;
  FDeclined.Free;
  FAdvice.Free;
  // Ohne Dienste: Antworten, die noch unterwegs sind, erreichen nichts mehr (Regel 3).
  FServices := Default(TAtlasRebuildServices);
  inherited Destroy;
end;

class function TAtlasRebuildService.KeyOf(const AProject: TAtlasCompileProject): string;
begin
  Result := TPathKeys.KeyOf(AProject.FileName) + '|' + LowerCase(AProject.Configuration) + '|' +
    LowerCase(AProject.Platform);
end;

class function TAtlasRebuildService.ModeOf(const AText: string): TAtlasRebuildMode;
var
  mIndex: Integer;
begin
  Result := TAtlasRebuildMode.Ask;
  for mIndex := 0 to High(cAutoRebuildNames) do
  begin
    if SameText(AText, cAutoRebuildNames[mIndex]) then
    begin
      Result := TAtlasRebuildMode(mIndex);
    end;
  end;
end;

function TAtlasRebuildService.Mode: TAtlasRebuildMode;
begin
  Result := TAtlasRebuildMode.Never;
  if Assigned(FServices.Mode) then
  begin
    Result := FServices.Mode();
  end;
end;

function TAtlasRebuildService.Eligible(const AProject: TAtlasCompileProject): Boolean;
begin
  // Nur Builds des Benutzers: nicht Atlas' Hintergrundprüfung, nicht Aufträge anderer (MCP, Schritte der Hilfe).
  Result := (Mode <> TAtlasRebuildMode.Never) and not AProject.Background and (AProject.RequestedBy = '') and
    (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]);
end;

procedure TAtlasRebuildService.Send(const AProject: TAtlasCompileProject; AStore: Boolean;
  const ADone: TProc<string>);
var
  mCompiler: string;
begin
  mCompiler := '';
  if Assigned(FServices.Compiler) then
  begin
    mCompiler := FServices.Compiler();
  end;
  if Assigned(FServices.Run) then
  begin
    if not FServices.Run(TAtlasRebuildAdvices.Arguments(AProject, mCompiler, AStore), ADone) and Assigned(ADone) then
    begin
      ADone('');
    end;
  end;
end;

procedure TAtlasRebuildService.Answered(const AKey, AAnswer: string);
var
  mAdvice: TAtlasRebuildAdvice;
begin
  FChecking.Remove(AKey);
  if TAtlasRebuildAdvices.ReadAdvice(AAnswer, mAdvice) then
  begin
    if mAdvice.Scope = TAtlasRebuildScope.None then
    begin
      FAdvice.Remove(AKey);
    end
    else
    begin
      FAdvice.AddOrSetValue(AKey, mAdvice);
    end;
  end;
end;

procedure TAtlasRebuildService.Poll(const AProject: TAtlasCompileProject);
var
  mKey: string;
begin
  if not Eligible(AProject) then
  begin
    Exit;
  end;
  mKey := KeyOf(AProject);
  if FChecking.ContainsKey(mKey) then
  begin
    Exit;
  end;
  FChecking.AddOrSetValue(mKey, True);
  Send(AProject, False,
    procedure(AAnswer: string)
    begin
      Answered(mKey, AAnswer);
    end);
end;

function TAtlasRebuildService.Apply(const AProject: TAtlasCompileProject; const AAdvice: TAtlasRebuildAdvice): Integer;
var
  mFile: string;
begin
  Result := 0;
  if not (Assigned(FServices.ListDcus) and Assigned(FServices.DeleteFile)) then
  begin
    Exit;
  end;
  for mFile in TAtlasRebuildAdvices.Select(FServices.ListDcus(AProject), AAdvice) do
  begin
    if FServices.DeleteFile(mFile) then
    begin
      Inc(Result);
    end;
  end;
end;

procedure TAtlasRebuildService.ApplyAndReport(const AProject: TAtlasCompileProject; const AAdvice: TAtlasRebuildAdvice);
var
  mCount: Integer;
begin
  mCount := Apply(AProject, AAdvice);
  if mCount > 0 then
  begin
    FServices.Message(TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.Done,
      [mCount, TAtlasRebuildAdvices.Reason(AAdvice)]));
  end
  else
  begin
    FServices.Message(TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.NoDcus, [TAtlasRebuildAdvices.Reason(AAdvice)]));
  end;
end;

function TAtlasRebuildService.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
var
  mKey, mDeclined: string;
  mAdvice: TAtlasRebuildAdvice;
begin
  Result := False;
  AReason := '';
  // Erzeugen (Build) übersetzt alle Units mit Quelltext neu: nichts zu löschen, kein Abbruch.
  if not Eligible(AProject) or (AProject.Kind <> TAtlasCompileKind.Make) then
  begin
    Exit;
  end;
  mKey := KeyOf(AProject);
  if FAdvice.TryGetValue(mKey, mAdvice) and (mAdvice.Scope <> TAtlasRebuildScope.None) then
  begin
    if (mAdvice.Scope = TAtlasRebuildScope.All) and not mAdvice.HasSourceUnits then
    begin
      // Älterer Server ohne Liste der Units mit Quelltext: nichts löschen, einmal je Befund melden (F-12).
      if not (FDeclined.TryGetValue(mKey, mDeclined) and (mDeclined = mAdvice.Signature)) then
      begin
        FDeclined.AddOrSetValue(mKey, mAdvice.Signature);
        FServices.Message(TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.NoSourceList,
          [TAtlasRebuildAdvices.Reason(mAdvice)]));
      end;
    end
    else if Mode = TAtlasRebuildMode.Always then
    begin
      FAdvice.Remove(mKey);
      ApplyAndReport(AProject, mAdvice);
    end
    else if not (FDeclined.TryGetValue(mKey, mDeclined) and (mDeclined = mAdvice.Signature)) then
    begin
      FAsking.AddOrSetValue(mKey, True);
      AReason := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.Cancelled, [TAtlasRebuildAdvices.Reason(mAdvice)]);
      Result := True;
    end;
  end;
  if not Result then
  begin
    Poll(AProject);
  end;
end;

procedure TAtlasRebuildService.CompileCancelled(const AProject: TAtlasCompileProject);
var
  mKey: string;
begin
  mKey := KeyOf(AProject);
  if FAsking.ContainsKey(mKey) then
  begin
    FAsking.Remove(mKey);
    AskLater(AProject, mKey);
  end;
end;

procedure TAtlasRebuildService.AskLater(const AProject: TAtlasCompileProject; const AKey: string);
begin
  if Assigned(FServices.Defer) then
  begin
    FServices.Defer(
      procedure
      begin
        Ask(AProject, AKey);
      end);
  end
  else
  begin
    Ask(AProject, AKey);
  end;
end;

procedure TAtlasRebuildService.Ask(const AProject: TAtlasCompileProject; const AKey: string);
var
  mAdvice: TAtlasRebuildAdvice;
  mReason: string;
  mDcus: TArray<string>;
begin
  if not (FAdvice.TryGetValue(AKey, mAdvice) and Assigned(FServices.Confirm)) then
  begin
    Exit;
  end;
  mDcus := nil;
  if Assigned(FServices.ListDcus) then
  begin
    mDcus := TAtlasRebuildAdvices.Select(FServices.ListDcus(AProject), mAdvice);
  end;
  if not FServices.Confirm(TAtlasRebuildAdvices.Question(mAdvice, mDcus)) then
  begin
    FDeclined.AddOrSetValue(AKey, mAdvice.Signature);
    FServices.Message(TAtlasRebuildTexts.Text(TAtlasRebuildTextId.Declined));
    Exit;
  end;
  FAdvice.Remove(AKey);
  ApplyAndReport(AProject, mAdvice);
  if Assigned(FServices.Start) and not FServices.Start(AProject, mReason) then
  begin
    FServices.Message(TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.StartFailed, [mReason]));
  end;
end;

procedure TAtlasRebuildService.Finished(const AProject: TAtlasCompileProject; ASucceeded: Boolean);
var
  mKey: string;
begin
  if (Mode = TAtlasRebuildMode.Never) or AProject.Background or
    not (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]) then
  begin
    Exit;
  end;
  mKey := KeyOf(AProject);
  FAdvice.Remove(mKey);
  FDeclined.Remove(mKey);
  if ASucceeded then
  begin
    // Der Build ist durch: dieser Stand ist die neue Grundlage des Vergleichs.
    Send(AProject, True, nil);
  end;
end;

function TAtlasRebuildService.HasAdvice(const AProject: TAtlasCompileProject): Boolean;
begin
  Result := FAdvice.ContainsKey(KeyOf(AProject));
end;

end.
