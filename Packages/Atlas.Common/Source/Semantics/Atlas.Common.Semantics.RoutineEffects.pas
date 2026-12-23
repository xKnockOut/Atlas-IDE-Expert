/// <summary>Ergebnis der Wirkungen einer Routine: je Art die erste Stelle auf dem kürzesten Weg und die
/// Grenzen.</summary>
/// <remarks>
/// Wirkungen einer Routine (#3928): blockiert sie (Datei, Netz, Prozess, Warten), greift sie auf die VCL bzw. FMX
/// zu, startet sie Threads? Je Art die erste Stelle auf dem kürzesten Weg, dazu die Exceptions aus „Kann auslösen“
/// (#2598) und offen ausgewiesene Grenzen. Gesammelt wird in Atlas.Common.Semantics.EffectAnalysis; hier stehen die
/// Daten, ihre Darstellung im Hover (Zeile „Wirkungen: …“ mit Link zur ersten Stelle, atlas.effects) und die
/// Tabelle der bekannten Aufrufe der Bibliothek (wie die Liste ioCalls von blocking-call-in-main-thread, #3635).
///
/// Eine Stelle hinter einem virtuellen Aufruf oder einem Interface steht mit „möglicherweise“: Welche Umsetzung läuft,
/// entscheidet erst die Laufzeit.
/// „kein VCL“ steht nur, wenn die Suche vollständig war, keine Routine unterhalb der Tiefe ungelesen blieb und jeder
/// Aufruf und jeder Zugriff aufgelöst oder bekannt ist.</remarks>
unit Atlas.Common.Semantics.RoutineEffects;

interface

uses
  System.JSON;

type
{$SCOPEDENUMS ON}
  /// <summary>Art einer Wirkung; FileIo bis Wait blockieren.</summary>
  TEffectKind = (FileIo, Network, Process, Wait, Vcl, Thread);
{$SCOPEDENUMS OFF}

  /// <summary>Erste Stelle einer Wirkung.</summary>
  TEffectSite = record
    Kind: TEffectKind;
    /// <summary>Aufruf bzw. Zugriff mit der Wirkung: „TFile.ReadAllBytes“, „Sleep“, „TLabel.Caption“.</summary>
    Call: string;
    /// <summary>Aufgerufene Routinen vom Ziel aus bis zu der mit der Stelle, ohne das Ziel; leer, wenn das Ziel
    /// selbst die Stelle enthält.</summary>
    Path: TArray<string>;
    /// <summary>Fundstelle des Aufrufs; Line ab 0.</summary>
    FileName: string;
    Line: Integer;
    /// <summary>Nur über eine von mehreren Umsetzungen eines virtuellen Aufrufs bzw. eines Interfaces erreicht.
    /// </summary>
    Possible: Boolean;
  end;

  TRoutineEffects = record
  public const
    /// <summary>So viele Exceptions nennt die Zeile, danach „…“.</summary>
    cMaxRaisesShown = 3;
  public
    Target: string;
    /// <summary>Verfolgte Aufrufebenen.</summary>
    Depth: Integer;
    /// <summary>Je Art höchstens eine Stelle, in der Reihenfolge des Fundes; eine sichere geht einer möglichen vor.
    /// </summary>
    Sites: TArray<TEffectSite>;
    /// <summary>Exception-Klassen aus „Kann auslösen“ (#2598); setzt der Aufrufer.</summary>
    Raises: TArray<string>;
    /// <summary>Aufrufe über virtual/Interface, deren Umsetzungen nicht alle verfolgt wurden, bzw. über
    /// Methodenzeiger.</summary>
    Virtuals: Integer;
    Pointers: Integer;
    /// <summary>Aufrufe und Zugriffe, die weder aufgelöst noch bekannt sind, asm-Blöcke und Routinen ohne lesbaren
    /// Rumpf: Dann steht kein „kein VCL“.</summary>
    Unresolved: Integer;
    /// <summary>Knoten- oder Zeitgrenze erreicht: Es kann mehr geben.</summary>
    Truncated: Boolean;
    /// <summary>Aufgerufene Routinen liegen tiefer als Depth und blieben ungelesen: Dann steht kein „kein VCL“. Für
    /// IsComplete zählt das nicht, sonst stünde „unvollständig“ bei fast jeder Routine.</summary>
    DepthReached: Boolean;
    /// <summary>Keine Wirkung gefunden.</summary>
    function IsEmpty: Boolean;
    /// <summary>Wurde bis zur Tiefe Depth alles verfolgt (keine offenen virtuellen Aufrufe oder Methodenzeiger,
    /// weder Knoten- noch Zeitgrenze erreicht)?</summary>
    function IsComplete: Boolean;
    /// <summary>Erste Fundstelle der Art AKind; False ohne.</summary>
    function Find(AKind: TEffectKind; out ASite: TEffectSite): Boolean;
    /// <summary>Die zuerst gefundene blockierende Stelle.</summary>
    function FirstBlocking(out ASite: TEffectSite): Boolean;
    /// <summary>„blockiert (Datei-IO über LoadIndex → TFile.ReadAllBytes) · kein VCL · wirft EFOpenError“, eine
    /// mögliche Stelle als „möglicherweise blockiert (…)“; '' ohne Wirkung.</summary>
    function Summary: string;
    /// <summary>Zeile „**Wirkungen:** …“ und „Erste Stelle: [Datei.pas:144](…)“; '' ohne Wirkung.</summary>
    function ToMarkdown: string;
    /// <summary>Wirkungen als Klartext: Überschrift mit Zusammenfassung, dazu die erste Stelle; '' ohne
    /// Wirkung.</summary>
    function ToPlainText: string;
    /// <summary>atlas.effects; nil ohne Wirkung. Der Aufrufer übernimmt das Objekt.</summary>
    function ToJson: TJSONObject;
  end;

  /// <summary>Bekannte Aufrufe der Bibliothek mit Wirkung, nach Typ und Name. Die Tabelle nennt die Klassen, die man
  /// benutzt (TIdHTTP), nicht die, die eine Methode deklarieren (TIdCustomHTTP).</summary>
  TKnownEffects = class
  public
    /// <summary>Wirkung des Aufrufs AContainer.AName (Typ ohne Unit; '' bei freien Routinen); False ohne.
    /// </summary>
    class function Classify(const AContainer, AName: string; out AKind: TEffectKind): Boolean; static;
    /// <summary>Die Einträge der Tabelle mit Klasse als „TEvent.WaitFor“ bzw. „TIdHTTP.*“ (jede Methode).</summary>
    class function ClassEntries: TArray<string>; static;
    /// <summary>Ist AContainer eine Basisklasse, deren Methoden jedes Objekt bzw. jede Komponente hat (TObject,
    /// TComponent …)? Eine Wirkung der abgeleiteten Klasse gilt für sie nicht: FHttp.Free ist kein Netzzugriff.
    /// </summary>
    class function IsCommonBase(const AContainer: string): Boolean; static;
    /// <summary>Gehört die Unit zur VCL bzw. zu FMX (Vcl.*, FMX.*)?</summary>
    class function IsUiUnit(const AUnitName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json;

type
{$SCOPEDENUMS ON}
  TEffectText = (Heading, FirstSite, Direct, Via, Blocks, VclAccess, NoVcl, Threads, Raises, Incomplete, Possible,
    FileIo, Network, Process, Wait);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Eintrag der Tabelle: Typ ('' = freie Routine), Name ('*' = jede Methode des Typs), Wirkung.
  /// </summary>
  TKnownEffect = record
    Container: string;
    Name: string;
    Kind: TEffectKind;
  end;

const
  cTexts: array[TEffectText] of TAtlasText = (
    (De: 'Wirkungen'; En: 'Effects'),
    (De: 'Erste Stelle'; En: 'First site'),
    (De: '%s: %s'; En: '%s: %s'),
    (De: '%s über %s'; En: '%s via %s'),
    (De: 'blockiert (%s)'; En: 'blocks (%s)'),
    (De: 'VCL-Zugriff (%s)'; En: 'VCL access (%s)'),
    (De: 'kein VCL'; En: 'no VCL'),
    (De: 'startet Threads (%s)'; En: 'starts threads (%s)'),
    (De: 'wirft %s'; En: 'raises %s'),
    (De: 'unvollständig'; En: 'incomplete'),
    (De: 'möglicherweise %s'; En: 'possibly %s'),
    (De: 'Datei-IO'; En: 'file I/O'),
    (De: 'Netz'; En: 'network'),
    (De: 'Prozess'; En: 'process'),
    (De: 'Warten'; En: 'waiting'));

  cKindNames: array[TEffectKind] of string = ('fileIo', 'network', 'process', 'wait', 'vcl', 'thread');
  cBlocking = [TEffectKind.FileIo, TEffectKind.Network, TEffectKind.Process, TEffectKind.Wait];
  cBlockingTexts: array[TEffectKind.FileIo..TEffectKind.Wait] of TEffectText = (TEffectText.FileIo,
    TEffectText.Network, TEffectText.Process, TEffectText.Wait);

  cKnown: array[0..43] of TKnownEffect = (
    (Container: ''; Name: 'Sleep'; Kind: TEffectKind.Wait),
    (Container: ''; Name: 'SleepEx'; Kind: TEffectKind.Wait),
    (Container: ''; Name: 'WaitForSingleObject'; Kind: TEffectKind.Wait),
    (Container: ''; Name: 'WaitForSingleObjectEx'; Kind: TEffectKind.Wait),
    (Container: ''; Name: 'WaitForMultipleObjects'; Kind: TEffectKind.Wait),
    (Container: ''; Name: 'MsgWaitForMultipleObjects'; Kind: TEffectKind.Wait),
    (Container: ''; Name: 'CheckSynchronize'; Kind: TEffectKind.Wait),
    (Container: 'TThread'; Name: 'Sleep'; Kind: TEffectKind.Wait),
    (Container: 'TThread'; Name: 'WaitFor'; Kind: TEffectKind.Wait),
    (Container: 'TEvent'; Name: 'WaitFor'; Kind: TEffectKind.Wait),
    (Container: 'TSimpleEvent'; Name: 'WaitFor'; Kind: TEffectKind.Wait),
    (Container: 'TMutex'; Name: 'WaitFor'; Kind: TEffectKind.Wait),
    (Container: 'TSemaphore'; Name: 'WaitFor'; Kind: TEffectKind.Wait),
    (Container: 'TTask'; Name: 'WaitForAll'; Kind: TEffectKind.Wait),
    (Container: 'TTask'; Name: 'WaitForAny'; Kind: TEffectKind.Wait),
    (Container: 'ITask'; Name: 'Wait'; Kind: TEffectKind.Wait),
    (Container: 'TFile'; Name: '*'; Kind: TEffectKind.FileIo),
    (Container: 'TDirectory'; Name: '*'; Kind: TEffectKind.FileIo),
    (Container: 'TStrings'; Name: 'LoadFromFile'; Kind: TEffectKind.FileIo),
    (Container: 'TStrings'; Name: 'SaveToFile'; Kind: TEffectKind.FileIo),
    (Container: 'TStringList'; Name: 'LoadFromFile'; Kind: TEffectKind.FileIo),
    (Container: 'TStringList'; Name: 'SaveToFile'; Kind: TEffectKind.FileIo),
    (Container: 'TMemoryStream'; Name: 'LoadFromFile'; Kind: TEffectKind.FileIo),
    (Container: 'TMemoryStream'; Name: 'SaveToFile'; Kind: TEffectKind.FileIo),
    (Container: 'TFileStream'; Name: 'Create'; Kind: TEffectKind.FileIo),
    (Container: 'THTTPClient'; Name: '*'; Kind: TEffectKind.Network),
    (Container: 'TNetHTTPClient'; Name: '*'; Kind: TEffectKind.Network),
    (Container: 'TIdHTTP'; Name: '*'; Kind: TEffectKind.Network),
    (Container: 'TRESTRequest'; Name: 'Execute'; Kind: TEffectKind.Network),
    (Container: 'TIdTCPClient'; Name: 'Connect'; Kind: TEffectKind.Network),
    (Container: ''; Name: 'CreateProcess'; Kind: TEffectKind.Process),
    (Container: ''; Name: 'ShellExecute'; Kind: TEffectKind.Process),
    (Container: ''; Name: 'ShellExecuteEx'; Kind: TEffectKind.Process),
    (Container: ''; Name: 'WinExec'; Kind: TEffectKind.Process),
    (Container: 'TTask'; Name: 'Run'; Kind: TEffectKind.Thread),
    (Container: 'TTask'; Name: 'Future'; Kind: TEffectKind.Thread),
    (Container: 'TParallel'; Name: 'For'; Kind: TEffectKind.Thread),
    (Container: 'TThread'; Name: 'CreateAnonymousThread'; Kind: TEffectKind.Thread),
    (Container: ''; Name: 'BeginThread'; Kind: TEffectKind.Thread),
    (Container: ''; Name: 'CreateThread'; Kind: TEffectKind.Thread),
    (Container: ''; Name: 'ShowMessage'; Kind: TEffectKind.Vcl),
    (Container: ''; Name: 'MessageDlg'; Kind: TEffectKind.Vcl),
    (Container: ''; Name: 'InputBox'; Kind: TEffectKind.Vcl),
    (Container: ''; Name: 'InputQuery'; Kind: TEffectKind.Vcl));

{ TKnownEffects }

/// <summary>Trifft AEntry den Namen AName? „*“ meint jede Methode; ein HTTP-Client anzulegen oder freizugeben ist aber
/// kein Netzzugriff.</summary>
function MatchesName(const AEntry: TKnownEffect; const AName: string): Boolean;
begin
  Result := SameText(AEntry.Name, AName) or ((AEntry.Name = '*') and
    not ((AEntry.Kind = TEffectKind.Network) and MatchText(AName, ['Create', 'Destroy', 'Free'])));
end;

class function TKnownEffects.Classify(const AContainer, AName: string; out AKind: TEffectKind): Boolean;
var
  mEntry: TKnownEffect;
begin
  AKind := TEffectKind.Wait;
  if AName = '' then
  begin
    Exit(False);
  end;
  for mEntry in cKnown do
  begin
    if SameText(mEntry.Container, AContainer) and MatchesName(mEntry, AName) then
    begin
      AKind := mEntry.Kind;
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TKnownEffects.ClassEntries: TArray<string>;
var
  mEntry: TKnownEffect;
begin
  Result := nil;
  for mEntry in cKnown do
  begin
    if mEntry.Container <> '' then
    begin
      Result := Result + [mEntry.Container + '.' + mEntry.Name];
    end;
  end;
end;

class function TKnownEffects.IsCommonBase(const AContainer: string): Boolean;
begin
  Result := MatchText(AContainer, ['TObject', 'TInterfacedObject', 'TPersistent', 'TInterfacedPersistent',
    'TComponent']);
end;

class function TKnownEffects.IsUiUnit(const AUnitName: string): Boolean;
begin
  Result := StartsText('Vcl.', AUnitName) or StartsText('FMX.', AUnitName);
end;

{ TRoutineEffects }

function TRoutineEffects.IsEmpty: Boolean;
begin
  Result := Length(Sites) = 0;
end;

function TRoutineEffects.IsComplete: Boolean;
begin
  Result := (Virtuals = 0) and (Pointers = 0) and not Truncated;
end;

function TRoutineEffects.Find(AKind: TEffectKind; out ASite: TEffectSite): Boolean;
var
  mSite: TEffectSite;
begin
  ASite := Default(TEffectSite);
  for mSite in Sites do
  begin
    if mSite.Kind = AKind then
    begin
      ASite := mSite;
      Exit(True);
    end;
  end;
  Result := False;
end;

function TRoutineEffects.FirstBlocking(out ASite: TEffectSite): Boolean;
var
  mSite: TEffectSite;
begin
  ASite := Default(TEffectSite);
  for mSite in Sites do
  begin
    if mSite.Kind in cBlocking then
    begin
      ASite := mSite;
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>„TFile.ReadAllBytes“ bzw. „LoadIndex → TFile.ReadAllBytes“.</summary>
function WayText(const ASite: TEffectSite): string;
begin
  Result := string.Join(' → ', ASite.Path + [ASite.Call]);
end;

/// <summary>„Datei-IO: Sleep“ bzw. „Datei-IO über LoadIndex → TFile.ReadAllBytes“.</summary>
function BlockingText(const ASite: TEffectSite): string;
var
  mKind: string;
begin
  mKind := cTexts[cBlockingTexts[ASite.Kind]].Text;
  if Length(ASite.Path) = 0 then
  begin
    Result := cTexts[TEffectText.Direct].Fmt([mKind, ASite.Call]);
  end
  else
  begin
    Result := cTexts[TEffectText.Via].Fmt([mKind, WayText(ASite)]);
  end;
end;

/// <summary>AText, bei einer nur möglichen Stelle mit „möglicherweise“ davor.</summary>
function WithCertainty(const ASite: TEffectSite; const AText: string): string;
begin
  Result := AText;
  if ASite.Possible then
  begin
    Result := cTexts[TEffectText.Possible].Fmt([AText]);
  end;
end;

function RaisesText(const ARaises: TArray<string>): string;
var
  mShown: TArray<string>;
begin
  mShown := Copy(ARaises, 0, TRoutineEffects.cMaxRaisesShown);
  Result := string.Join(', ', mShown);
  if Length(ARaises) > TRoutineEffects.cMaxRaisesShown then
  begin
    Result := Result + ' …';
  end;
end;

function TRoutineEffects.Summary: string;
var
  mParts: TArray<string>;
  mSite: TEffectSite;
begin
  Result := '';
  if IsEmpty then
  begin
    Exit;
  end;
  mParts := nil;
  if FirstBlocking(mSite) then
  begin
    mParts := mParts + [WithCertainty(mSite, cTexts[TEffectText.Blocks].Fmt([BlockingText(mSite)]))];
  end;
  if Find(TEffectKind.Vcl, mSite) then
  begin
    mParts := mParts + [WithCertainty(mSite, cTexts[TEffectText.VclAccess].Fmt([WayText(mSite)]))];
  end
  else if IsComplete and not DepthReached and (Unresolved = 0) then
  begin
    mParts := mParts + [cTexts[TEffectText.NoVcl].Text];
  end;
  if Find(TEffectKind.Thread, mSite) then
  begin
    mParts := mParts + [WithCertainty(mSite, cTexts[TEffectText.Threads].Fmt([WayText(mSite)]))];
  end;
  if Length(Raises) > 0 then
  begin
    mParts := mParts + [cTexts[TEffectText.Raises].Fmt([RaisesText(Raises)])];
  end;
  if not IsComplete then
  begin
    mParts := mParts + [cTexts[TEffectText.Incomplete].Text];
  end;
  Result := string.Join(' · ', mParts);
end;

/// <summary>Index in Sites der Stelle, auf die der Hover verweist: die erste blockierende, sonst die erste überhaupt.
/// </summary>
function LeadIndex(const AEffects: TRoutineEffects): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AEffects.Sites) do
  begin
    if AEffects.Sites[mIndex].Kind in cBlocking then
    begin
      Exit(mIndex);
    end;
  end;
  Result := 0;
end;

/// <summary>„Cache.pas:144“ (Zeile ab 1).</summary>
function PlaceText(const ASite: TEffectSite): string;
begin
  Result := ExtractFileName(ASite.FileName) + ':' + IntToStr(ASite.Line + 1);
end;

function TRoutineEffects.ToMarkdown: string;
var
  mSite: TEffectSite;
begin
  Result := '';
  if IsEmpty then
  begin
    Exit;
  end;
  Result := '**' + cTexts[TEffectText.Heading].Text + ':** ' + Summary;
  mSite := Sites[LeadIndex(Self)];
  if mSite.FileName <> '' then
  begin
    Result := Result + #10#10 + cTexts[TEffectText.FirstSite].Text + ': [' + PlaceText(mSite) + '](' +
      TDocumentUris.FromPath(mSite.FileName) + '#L' + IntToStr(mSite.Line + 1) + ')';
  end;
end;

function TRoutineEffects.ToPlainText: string;
var
  mSite: TEffectSite;
begin
  Result := '';
  if IsEmpty then
  begin
    Exit;
  end;
  Result := cTexts[TEffectText.Heading].Text + ': ' + Summary;
  mSite := Sites[LeadIndex(Self)];
  if mSite.FileName <> '' then
  begin
    Result := Result + #10 + cTexts[TEffectText.FirstSite].Text + ': ' + PlaceText(mSite);
  end;
end;

function SiteJson(const ASite: TEffectSite): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'kind', cKindNames[ASite.Kind]);
  TJsonBuild.AddText(Result, 'call', ASite.Call);
  if Length(ASite.Path) > 0 then
  begin
    Result.AddPair('path', TJsonBuild.Strings(ASite.Path));
  end;
  TJsonBuild.AddText(Result, 'file', ASite.FileName);
  if ASite.FileName <> '' then
  begin
    TJsonBuild.AddNumber(Result, 'line', ASite.Line);
  end;
  if ASite.Possible then
  begin
    TJsonBuild.AddFlag(Result, 'possible', True);
  end;
end;

function TRoutineEffects.ToJson: TJSONObject;
var
  mSites: TJSONArray;
  mSite: TEffectSite;
begin
  Result := nil;
  if IsEmpty then
  begin
    Exit;
  end;
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'summary', Summary);
  TJsonBuild.AddNumber(Result, 'depth', Depth);
  mSites := TJSONArray.Create;
  for mSite in Sites do
  begin
    mSites.AddElement(SiteJson(mSite));
  end;
  Result.AddPair('sites', mSites);
  // Die Stelle, die der Hover als „Erste Stelle“ nennt (Index in sites).
  TJsonBuild.AddNumber(Result, 'lead', LeadIndex(Self));
  if Length(Raises) > 0 then
  begin
    Result.AddPair('raises', TJsonBuild.Strings(Raises));
  end;
  if Virtuals > 0 then
  begin
    TJsonBuild.AddNumber(Result, 'virtualCalls', Virtuals);
  end;
  if Pointers > 0 then
  begin
    TJsonBuild.AddNumber(Result, 'methodPointers', Pointers);
  end;
  TJsonBuild.AddFlag(Result, 'truncated', Truncated);
  if DepthReached then
  begin
    TJsonBuild.AddFlag(Result, 'depthReached', True);
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Semantics.RoutineEffects', cTexts);

end.
