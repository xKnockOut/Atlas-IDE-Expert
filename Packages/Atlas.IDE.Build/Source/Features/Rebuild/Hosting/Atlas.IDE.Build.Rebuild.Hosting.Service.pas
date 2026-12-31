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
unit Atlas.IDE.Build.Rebuild.Hosting.Service;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Rebuild.Contract;

type
  /// <summary>Eine Änderung aus der Antwort des Servers.</summary>
  TAtlasRebuildChange = record
    Kind: string;
    Name: string;
    Before: string;
    After: string;
  end;

  /// <summary>Befund des Servers: was neu zu übersetzen ist und warum.</summary>
  TAtlasRebuildAdvice = record
    Scope: TAtlasRebuildScope;
    Units: TArray<string>;
    Changes: TArray<TAtlasRebuildChange>;
    /// <summary>Zahl aller Änderungen (Changes nennt nur die ersten).</summary>
    ChangeCount: Integer;
    /// <summary>Units mit Quelltext (nur bei „All“); nur deren .dcu dürfen weg.</summary>
    SourceUnits: TArray<string>;
    /// <summary>Der Server hat sourceUnits geschickt (ab 2.5.0); ohne Liste löscht der Dienst bei „All“ nichts.
    /// </summary>
    HasSourceUnits: Boolean;
    /// <summary>Kennzeichnet den Befund; ein „Nein“ des Benutzers gilt nur für ihn.</summary>
    function Signature: string;
  end;

  TAtlasRebuildService = class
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
    /// <summary>Argumente des Serverbefehls: [{"project", "config", "platform", "compiler", "mode"}].</summary>
    class function Arguments(const AProject: TAtlasCompileProject; const ACompiler: string; AStore: Boolean): string;
      static;
    /// <summary>Befund aus der Antwort; False bei leerer oder unlesbarer Antwort, bei „pending“ (Graph fehlt) und bei
    /// einem Stand, den der Server nicht kennt.</summary>
    class function ReadAdvice(const AAnswer: string; out AAdvice: TAtlasRebuildAdvice): Boolean; static;
    /// <summary>Grund in einem Satz: die ersten Änderungen, dann „und n weitere“.</summary>
    class function Reason(const AAdvice: TAtlasRebuildAdvice): string; static;
    /// <summary>Die .dcu aus ADcus, die laut AAdvice zu löschen sind (bei „All“ die der Units mit Quelltext, ohne
    /// deren Liste keine; sonst die der genannten Units); nie eine andere Datei.</summary>
    class function Select(const ADcus: TArray<string>; const AAdvice: TAtlasRebuildAdvice): TArray<string>; static;
    /// <summary>Rückfrage: Grund, Umfang, Zahl der zu löschenden .dcu (ADcus, schon ausgewählt) und ihre Ordner.
    /// </summary>
    class function Question(const AAdvice: TAtlasRebuildAdvice; const ADcus: TArray<string>): string; static;
    /// <summary>Fragt den Server nach dem Stand von AProject (asynchron, höchstens eine Frage je Projekt).</summary>
    procedure Poll(const AProject: TAtlasCompileProject);
    /// <summary>Vor dem Compile: True bricht ihn ab (AReason im Meldungsfenster; die Rückfrage folgt in
    /// CompileCancelled).</summary>
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
    /// <summary>Der Compile wurde abgebrochen: stellt die vorgesehene Rückfrage.</summary>
    procedure CompileCancelled(const AProject: TAtlasCompileProject);
    /// <summary>Der Compile ist beendet: vergisst Befund und Ablehnung; nach Erfolg merkt der Server den Stand als neue
    /// Grundlage.</summary>
    procedure Finished(const AProject: TAtlasCompileProject; ASucceeded: Boolean);
    /// <summary>Befund liegt vor (Tests).</summary>
    [TestSeam]
    function HasAdvice(const AProject: TAtlasCompileProject): Boolean;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.IDE.Build.Rebuild.Hosting.Texts;

const
  cMaxReasons = 3;
  cDcuExtension = '.dcu';

function ScopeOf(const AName: string): TAtlasRebuildScope;
begin
  Result := TAtlasRebuildScope.None;
  if SameText(AName, 'all') then
  begin
    Result := TAtlasRebuildScope.All;
  end
  else if SameText(AName, 'units') then
  begin
    Result := TAtlasRebuildScope.Units;
  end;
end;

function ReadChange(AValue: TJSONValue; out AChange: TAtlasRebuildChange): Boolean;
var
  mObject: TJSONObject;
begin
  AChange := Default(TAtlasRebuildChange);
  mObject := TJsonRead.AsObject(AValue);
  Result := mObject <> nil;
  if Result then
  begin
    AChange.Kind := TJsonRead.Text(mObject, 'kind');
    AChange.Name := TJsonRead.Text(mObject, 'name');
    AChange.Before := TJsonRead.Text(mObject, 'before');
    AChange.After := TJsonRead.Text(mObject, 'after');
  end;
end;

{$SCOPEDENUMS ON}
type
  /// <summary>Art einer Änderung, wie sie der Server nennt.</summary>
  TChangeKind = (Compiler, Defines, SearchPaths, Setting, FileAdded, FileRemoved, FileChanged);
{$SCOPEDENUMS OFF}

const
  cKindNames: array[TChangeKind] of string = ('compiler', 'defines', 'searchPaths', 'setting', 'fileAdded',
    'fileRemoved', 'fileChanged');

function KindOf(const AName: string): TChangeKind;
var
  mKind: TChangeKind;
begin
  Result := TChangeKind.FileChanged;
  for mKind := Low(TChangeKind) to High(TChangeKind) do
  begin
    if cKindNames[mKind] = AName then
    begin
      Result := mKind;
    end;
  end;
end;

function DefineText(const AChange: TAtlasRebuildChange): string;
begin
  if AChange.After <> '' then
  begin
    Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonDefineAdded, [AChange.Name]);
  end
  else
  begin
    Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonDefineRemoved, [AChange.Name]);
  end;
end;

function ChangeText(const AChange: TAtlasRebuildChange): string;
var
  mFile: string;
begin
  // Der Pfad kommt vom Server mit \ (Windows); Dateiname ohne Ordner.
  mFile := Copy(AChange.Name, LastDelimiter('\/', AChange.Name) + 1, MaxInt);
  case KindOf(AChange.Kind) of
    TChangeKind.Compiler:
      Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonCompiler, [AChange.Before, AChange.After]);
    TChangeKind.Defines:
      Result := DefineText(AChange);
    TChangeKind.SearchPaths:
      Result := TAtlasRebuildTexts.Text(TAtlasRebuildTextId.ReasonSearchPaths);
    TChangeKind.Setting:
      Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonSetting, [AChange.Name, AChange.Before,
        AChange.After]);
    TChangeKind.FileAdded:
      Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonFileAdded, [mFile]);
    TChangeKind.FileRemoved:
      Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonFileRemoved, [mFile]);
  else
    Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonFileChanged, [mFile]);
  end;
end;

{ TAtlasRebuildAdvice }

function TAtlasRebuildAdvice.Signature: string;
begin
  Result := IntToStr(Ord(Scope)) + '|' + IntToStr(ChangeCount) + '|' + string.Join(',', Units);
  if Length(Changes) > 0 then
  begin
    Result := Result + '|' + Changes[0].Kind + '|' + Changes[0].Name + '|' + Changes[0].After;
  end;
end;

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

class function TAtlasRebuildService.Arguments(const AProject: TAtlasCompileProject; const ACompiler: string;
  AStore: Boolean): string;
var
  mMode: string;
begin
  mMode := 'check';
  if AStore then
  begin
    mMode := 'store';
  end;
  Result := '[{"project":' + TJsonText.Quote(AProject.FileName) + ',"config":' +
    TJsonText.Quote(AProject.Configuration) + ',"platform":' + TJsonText.Quote(AProject.Platform) +
    ',"compiler":' + TJsonText.Quote(ACompiler) + ',"mode":' + TJsonText.Quote(mMode) + '}]';
end;

class function TAtlasRebuildService.ReadAdvice(const AAnswer: string; out AAdvice: TAtlasRebuildAdvice): Boolean;
var
  mRoot: TJSONObject;
  mItem: TJSONValue;
  mChange: TAtlasRebuildChange;
begin
  AAdvice := Default(TAtlasRebuildAdvice);
  mRoot := TJsonRead.ParseObject(AAnswer);
  try
    Result := (mRoot <> nil) and not TJsonRead.Flag(mRoot, 'pending') and TJsonRead.Flag(mRoot, 'known');
    if not Result then
    begin
      Exit;
    end;
    AAdvice.Scope := ScopeOf(TJsonRead.Text(mRoot, 'scope'));
    AAdvice.ChangeCount := TJsonRead.Int(mRoot, 'changeCount');
    mItem := TJsonRead.Value(mRoot, 'units');
    if mItem is TJSONArray then
    begin
      for mItem in TJSONArray(mItem) do
      begin
        AAdvice.Units := AAdvice.Units + [mItem.Value];
      end;
    end;
    mItem := TJsonRead.Value(mRoot, 'sourceUnits');
    AAdvice.HasSourceUnits := mItem is TJSONArray;
    if AAdvice.HasSourceUnits then
    begin
      for mItem in TJSONArray(mItem) do
      begin
        AAdvice.SourceUnits := AAdvice.SourceUnits + [mItem.Value];
      end;
    end;
    mItem := TJsonRead.Value(mRoot, 'changes');
    if mItem is TJSONArray then
    begin
      for mItem in TJSONArray(mItem) do
      begin
        if ReadChange(mItem, mChange) then
        begin
          AAdvice.Changes := AAdvice.Changes + [mChange];
        end;
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasRebuildService.Reason(const AAdvice: TAtlasRebuildAdvice): string;
var
  mTexts: TArray<string>;
  mIndex, mRest: Integer;
begin
  mTexts := nil;
  for mIndex := 0 to High(AAdvice.Changes) do
  begin
    if mIndex >= cMaxReasons then
    begin
      Break;
    end;
    mTexts := mTexts + [ChangeText(AAdvice.Changes[mIndex])];
  end;
  Result := string.Join('; ', mTexts);
  mRest := AAdvice.ChangeCount - Length(mTexts);
  if mRest > 0 then
  begin
    Result := Result + ' ' + TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.ReasonMore, [mRest]);
  end;
end;

class function TAtlasRebuildService.Select(const ADcus: TArray<string>; const AAdvice: TAtlasRebuildAdvice):
  TArray<string>;
var
  mFile, mName: string;
  mWanted: TArray<string>;
  mNames: THashSet<string>;
begin
  Result := nil;
  if AAdvice.Scope = TAtlasRebuildScope.None then
  begin
    Exit;
  end;
  // P-05: sourceUnits umfasst den ganzen Uses-Graphen; ein Satz statt einer Schleife je .dcu.
  mWanted := AAdvice.Units;
  if AAdvice.Scope = TAtlasRebuildScope.All then
  begin
    // Nur .dcu mit Quelltext; ohne Liste (älterer Server) nichts.
    mWanted := AAdvice.SourceUnits;
  end;
  // Kleingeschrieben wie SameText (nur ASCII); FPC kennt THashSet.Create(Comparer) nicht.
  mNames := THashSet<string>.Create;
  try
    for mName in mWanted do
    begin
      mNames.Add(LowerCase(mName));
    end;
    for mFile in ADcus do
    begin
      if SameText(ExtractFileExt(mFile), cDcuExtension) and
        mNames.Contains(LowerCase(ChangeFileExt(ExtractFileName(mFile), ''))) then
      begin
        Result := Result + [mFile];
      end;
    end;
  finally
    mNames.Free;
  end;
end;

class function TAtlasRebuildService.Question(const AAdvice: TAtlasRebuildAdvice; const ADcus: TArray<string>):
  string;
var
  mWhat, mFile, mFolder: string;
  mFolders: TArray<string>;
  mKnown: Boolean;
  mIndex: Integer;
begin
  if AAdvice.Scope = TAtlasRebuildScope.All then
  begin
    mWhat := TAtlasRebuildTexts.Text(TAtlasRebuildTextId.WhatAll);
  end
  else
  begin
    mWhat := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.WhatUnits, [Length(AAdvice.Units)]);
  end;
  mFolders := nil;
  for mFile in ADcus do
  begin
    mFolder := ExtractFileDir(mFile.Replace('/', PathDelim));
    mKnown := False;
    for mIndex := 0 to High(mFolders) do
    begin
      mKnown := mKnown or TPathKeys.Same(mFolders[mIndex], mFolder);
    end;
    if not mKnown then
    begin
      mFolders := mFolders + [mFolder];
    end;
  end;
  Result := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.Question, [Reason(AAdvice), mWhat, Length(ADcus),
    string.Join(', ', mFolders)]);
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
    if not FServices.Run(Arguments(AProject, mCompiler, AStore), ADone) and Assigned(ADone) then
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
  if ReadAdvice(AAnswer, mAdvice) then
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
  for mFile in Select(FServices.ListDcus(AProject), AAdvice) do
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
    FServices.Message(TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.Done, [mCount, Reason(AAdvice)]));
  end
  else
  begin
    FServices.Message(TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.NoDcus, [Reason(AAdvice)]));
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
        FServices.Message(TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.NoSourceList, [Reason(mAdvice)]));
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
      AReason := TAtlasRebuildTexts.Fmt(TAtlasRebuildTextId.Cancelled, [Reason(mAdvice)]);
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
    mDcus := Select(FServices.ListDcus(AProject), mAdvice);
  end;
  if not FServices.Confirm(Question(mAdvice, mDcus)) then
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
