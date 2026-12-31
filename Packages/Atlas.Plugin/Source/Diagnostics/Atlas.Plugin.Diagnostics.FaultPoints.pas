/// <summary>Stellen, an denen der Selbsttest Störungen in die laufende IDE gibt.</summary>
/// <remarks>
/// Der Selbsttest (#4013) prüft die Notfallpfade, indem er Fehler auslöst, wo sie sonst zufällig entstehen: Die
/// Sicherung je Funktion fragt vor jedem geschützten Aufruf (BeforeFeature), die Vervollständigung vor jeder Abfrage
/// einer Datenquelle (BeforeProvider), die Verbindung zum Server vor jeder Antwort (Take mit ServerStall). Woher die
/// Störungen kommen, sagt allein die Quelle, die Base mit Use einsetzt, solange ein Modul IAtlasFaultInjection
/// anmeldet; das Modul Selbsttest liegt keinem Release bei. Ohne Quelle kostet jede Stelle einen Vergleich (Active) und
/// löst nichts aus.
/// Die Quelle wird unter einer Sperre gefragt: Use(nil) kehrt erst zurück, wenn niemand mehr in ihr ist, und ihr
/// Package kann danach entladen werden. Alles darf aus jedem Thread kommen. Die Quelle ist mit Absicht prozessweit: Die
/// Sicherung (TAtlasGuard) ist statisch und hat keinen Konstruktor, der sie entgegennähme.</remarks>
unit Atlas.Plugin.Diagnostics.FaultPoints;

interface

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Contract.Faults;

type
  /// <summary>Nimmt die nächste fällige Störung der Art AKind für AName; False ohne. Kehrt sofort zurück.</summary>
  TAtlasFaultSource = reference to function(AKind: TAtlasFaultKind; const AName: string;
    out AFault: TAtlasFault): Boolean;

  /// <summary>Einhängepunkte der Störungen.</summary>
  TAtlasFaultPoints = class
  private class var
    FLock: TObject;
    FSource: TAtlasFaultSource;
    FActive: Boolean;
    /// <summary>Zeit, in der zuletzt eine Quelle gesetzt war; Ende 0, solange sie es noch ist oder nie war.</summary>
    FStartedAt: TDateTime;
    FEndedAt: TDateTime;
  public
    /// <summary>Legt die Sperre an.</summary>
    class constructor Create;
    /// <summary>Entfernt die Quelle und gibt die Sperre frei.</summary>
    class destructor Destroy;
    /// <summary>Setzt die Quelle; nil entfernt sie und wartet, bis kein Thread mehr in ihr ist.</summary>
    class procedure Use(const ASource: TAtlasFaultSource); static;
    /// <summary>Fragt die Quelle nach einer Störung AKind für AName; ohne Quelle False.</summary>
    class function Take(AKind: TAtlasFaultKind; const AName: string; out AFault: TAtlasFault): Boolean; static;
    /// <summary>Vor einem geschützten Aufruf von AFeature: hält den Hauptthread auf (TimerStall) oder wirft
    /// EAtlasInjectedFault (TimerThrow), wenn die Quelle das für diese Funktion will.</summary>
    class procedure BeforeFeature(AFeature: TAtlasFeature); static;
    /// <summary>Vor einer Anfrage an die Datenquelle AName: wirft EAtlasInjectedFault, wenn die Quelle das will.
    /// </summary>
    class procedure BeforeProvider(const AName: string); static;
    /// <summary>Name von AFeature, wie Szenarien ihn nennen („DesignerBar“); in keiner Sprache übersetzt.</summary>
    class function NameOf(AFeature: TAtlasFeature): string; static;
    /// <summary>Funktion zu AName (Groß- und Kleinschreibung gleich); False, wenn es keine gibt.</summary>
    class function FindFeature(const AName: string; out AFeature: TAtlasFeature): Boolean; static;
    /// <summary>Geschah etwas zur Zeit AAt, während Störungen wirkten, die inzwischen vorbei sind? Der Wächter meldet
    /// einen Hänger erst einen Augenblick nach seinem Ende.</summary>
    class function BelongsToEndedFaults(AAt: TDateTime): Boolean; static;
    /// <summary>Gibt es eine Quelle?</summary>
    class property Active: Boolean read FActive;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.TypInfo,
  Atlas.Text.Locked;

const
  /// <summary>Text der ausgelösten Ausnahme (nur Protokoll).</summary>
  cInjected = 'Injected by the self-test: %s';

{ TAtlasFaultPoints }

class constructor TAtlasFaultPoints.Create;
begin
  FLock := TAtlasSharedLock.New;
end;

class destructor TAtlasFaultPoints.Destroy;
begin
  Use(nil);
  FreeAndNil(FLock);
end;

class procedure TAtlasFaultPoints.Use(const ASource: TAtlasFaultSource);
begin
  if FLock = nil then
  begin
    Exit;
  end;
  TMonitor.Enter(FLock);
  try
    if Assigned(ASource) then
    begin
      FStartedAt := Now;
      FEndedAt := 0;
    end
    else if FActive then
    begin
      FEndedAt := Now;
    end;
    FSource := ASource;
    FActive := Assigned(FSource);
  finally
    TMonitor.Exit(FLock);
  end;
end;

class function TAtlasFaultPoints.Take(AKind: TAtlasFaultKind; const AName: string; out AFault: TAtlasFault): Boolean;
begin
  Result := False;
  AFault := Default(TAtlasFault);
  if not FActive or (FLock = nil) then
  begin
    Exit;
  end;
  TMonitor.Enter(FLock);
  try
    if Assigned(FSource) then
    begin
      Result := FSource(AKind, AName, AFault);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

class function TAtlasFaultPoints.BelongsToEndedFaults(AAt: TDateTime): Boolean;
begin
  Result := False;
  if FLock = nil then
  begin
    Exit;
  end;
  TMonitor.Enter(FLock);
  try
    // Ohne beendete Störung ist das Ende 0 und liegt vor jeder Zeit.
    Result := (AAt >= FStartedAt) and (AAt <= FEndedAt);
  finally
    TMonitor.Exit(FLock);
  end;
end;

class procedure TAtlasFaultPoints.BeforeFeature(AFeature: TAtlasFeature);
var
  mName: string;
  mFault: TAtlasFault;
begin
  if not FActive then
  begin
    Exit;
  end;
  mName := NameOf(AFeature);
  // Ein Hänger ist nur im Hauptthread einer; Arbeiter lassen die Störung für ihn liegen.
  if (TThread.CurrentThread.ThreadID = MainThreadID) and Take(TAtlasFaultKind.TimerStall, mName, mFault) then
  begin
    TThread.Sleep(mFault.Ms);
  end;
  if Take(TAtlasFaultKind.TimerThrow, mName, mFault) then
  begin
    raise EAtlasInjectedFault.CreateFmt(cInjected, [mName]);
  end;
end;

class procedure TAtlasFaultPoints.BeforeProvider(const AName: string);
var
  mFault: TAtlasFault;
begin
  if FActive and Take(TAtlasFaultKind.ProviderThrow, AName, mFault) then
  begin
    raise EAtlasInjectedFault.CreateFmt(cInjected, [AName]);
  end;
end;

class function TAtlasFaultPoints.NameOf(AFeature: TAtlasFeature): string;
begin
  Result := GetEnumName(TypeInfo(TAtlasFeature), Ord(AFeature));
end;

class function TAtlasFaultPoints.FindFeature(const AName: string; out AFeature: TAtlasFeature): Boolean;
var
  mFeature: TAtlasFeature;
begin
  AFeature := Low(TAtlasFeature);
  Result := False;
  for mFeature := Low(TAtlasFeature) to High(TAtlasFeature) do
  begin
    if SameText(NameOf(mFeature), AName) then
    begin
      AFeature := mFeature;
      Exit(True);
    end;
  end;
end;

end.
