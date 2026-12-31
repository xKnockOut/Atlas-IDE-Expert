/// <summary>Was unused-public-member außerhalb der geprüften Datei findet, über Prüfläufe hinweg gemerkt.</summary>
/// <remarks>
/// Was unused-public-member außerhalb der geprüften Datei findet, über Prüfläufe hinweg (#1102): Ob ein Mitglied in
/// den anderen Dateien der Projektgruppe, in Formularen oder String-Literalen verwendet wird, welche Klassen dort
/// registriert werden und ob alle Formulare lesbar sind. Die Regel liest dafür bei jeder Prüfung alle Dateien mit
/// dem Namen, parst sie und löst jedes Vorkommen auf; das war im Diagnoselog der größte Teil der Prüfzeit einer Unit
/// (gemessen am Repository selbst: 72 % aller Regelzeit), nach jedem Tastendruck von vorn.
///
/// Die Antworten liegen im Gedächtnis der Prüfregeln (ICheckMemory) je geprüfter Datei, zusammen mit einem
/// Fingerabdruck dessen, wovon sie abhängen:
/// - die Dateien und Formulare des Suchbereichs samt Testprojekt-Zuordnung,
/// - der Stand jeder anderen Datei im Index (Hash des Inhalts, sonst Zeitstempel). Der Index übernimmt auch den
///   ungespeicherten Stand geöffneter Dateien (Tipp-Pause, #492); Formulardateien ändern sich mit ihrer Unit,
/// - der interface-Teil der geprüften Datei, wie ihn der Index sieht: Die Namensauflösung in den anderen Dateien
///   sieht nur ihn. Wer im implementation-Teil tippt, ändert den Fingerabdruck nicht,
/// - die Optionen der Regel.
/// Ändert sich etwas davon, rechnet die Regel alles neu. Steht eine Datei ohne Hash und Zeitstempel im Index (Tests
/// ohne Baustufe), merkt sie nichts.
/// </remarks>
unit Rules.Internals.Builtin.PublicMembers.Verdicts;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Contract;

type
{$SCOPEDENUMS ON}
  TPublicMemberUsage = (Used, Unused, OnlyTests);
{$SCOPEDENUMS OFF}

  /// <summary>Verwendung eines Mitglieds außerhalb der geprüften Datei.</summary>
  TPublicMemberVerdict = record
    Usage: TPublicMemberUsage;
    /// <summary>Name des ersten Testprojekts bei OnlyTests.</summary>
    TestProject: string;
    /// <summary>Urteil AUsage; ATestProject nennt bei OnlyTests das erste Testprojekt.</summary>
    class function Create(AUsage: TPublicMemberUsage; const ATestProject: string): TPublicMemberVerdict; static;
  end;

  /// <summary>Antworten außerhalb der geprüften Datei für einen Fingerabdruck.</summary>
  TPublicMemberVerdicts = class
  private
    FUsages: TDictionary<string, TPublicMemberVerdict>;
    FRegistered: TDictionary<string, Boolean>;
    FFormsState: Integer;
  public
    /// <summary>Leerer Speicher.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Schlüssel eines Mitglieds: Art, Container, Name und Parametertypen (Überladungen einzeln).</summary>
    class function KeyOf(const ASymbol: TIndexSymbol): string; static;
    /// <summary>Gemerktes Urteil zum Symbol ASymbol; False, wenn es noch keins gibt.</summary>
    function TryUsage(const ASymbol: TIndexSymbol; out AVerdict: TPublicMemberVerdict): Boolean;
    /// <summary>Merkt das Urteil AVerdict zum Symbol ASymbol.</summary>
    procedure AddUsage(const ASymbol: TIndexSymbol; const AVerdict: TPublicMemberVerdict);
    /// <summary>Registriert eine andere Datei die Klasse AShort (Kurzname)?</summary>
    function TryRegistered(const AShort: string; out ARegistered: Boolean): Boolean;
    /// <summary>Merkt, ob der Kurzname AShort registriert ist.</summary>
    procedure AddRegistered(const AShort: string; ARegistered: Boolean);
    /// <summary>0 = noch nicht geprüft, 1 = alle Formulardateien lesbar, 2 = mindestens eine nicht.</summary>
    property FormsState: Integer read FFormsState write FFormsState;
  end;

  /// <summary>Fingerabdruck über Teile (FNV-1a mit 64 Bit, fortlaufend): Der Text der Teile wird nicht gehalten.
  /// </summary>
  TPublicMemberFingerprint = record
  private
    FHash: UInt64;
    FParts: Int64;
    FCacheable: Boolean;
  public
    /// <summary>Leerer Abdruck (FNV-1a-Startwert).</summary>
    class function Start: TPublicMemberFingerprint; static;
    /// <summary>Nimmt den Text APart mit Trenner in den Abdruck auf.</summary>
    procedure Add(const APart: string); overload;
    /// <summary>Nimmt die Zahl AValue in den Abdruck auf.</summary>
    procedure Add(AValue: Int64); overload;
    /// <summary>Stand der Datei AFileName im Index: Hash des Inhalts, sonst Zeitstempel; '?' für Dateien ohne
    /// Eintrag. Ohne beides ist nicht zu erkennen, ob sie sich ändert: Dann merkt die Regel nichts.</summary>
    procedure AddFile(const AIndex: ISymbolIndex; const AFileName: string);
    /// <summary>interface-Teil von AUnit, wie die anderen Dateien ihn sehen (ohne Positionen).</summary>
    procedure AddInterface(const AUnit: TUnitIndex);
    /// <summary>Teil, ohne den die Regel nichts merken darf (z. B. die eigene Datei fehlt im Index).</summary>
    procedure Spoil;
    /// <summary>'' = nicht zu merken.</summary>
    function Value: string;
  end;

implementation

{ TPublicMemberVerdict }

class function TPublicMemberVerdict.Create(AUsage: TPublicMemberUsage;
  const ATestProject: string): TPublicMemberVerdict;
begin
  Result.Usage := AUsage;
  Result.TestProject := ATestProject;
end;

{ TPublicMemberVerdicts }

constructor TPublicMemberVerdicts.Create;
begin
  inherited Create;
  FUsages := TDictionary<string, TPublicMemberVerdict>.Create;
  FRegistered := TDictionary<string, Boolean>.Create;
end;

destructor TPublicMemberVerdicts.Destroy;
begin
  FRegistered.Free;
  FUsages.Free;
  inherited;
end;

class function TPublicMemberVerdicts.KeyOf(const ASymbol: TIndexSymbol): string;
begin
  Result := LowerCase(Format('%d:%s.%s(%s)', [Ord(ASymbol.Kind), ASymbol.Container, ASymbol.Name,
    string.Join(',', ASymbol.ParamTypes)]));
  if ASymbol.HasDirective('overload') then
  begin
    Result := Result + ':overload';
  end;
end;

function TPublicMemberVerdicts.TryUsage(const ASymbol: TIndexSymbol; out AVerdict: TPublicMemberVerdict): Boolean;
begin
  Result := FUsages.TryGetValue(KeyOf(ASymbol), AVerdict);
end;

procedure TPublicMemberVerdicts.AddUsage(const ASymbol: TIndexSymbol; const AVerdict: TPublicMemberVerdict);
begin
  FUsages.AddOrSetValue(KeyOf(ASymbol), AVerdict);
end;

function TPublicMemberVerdicts.TryRegistered(const AShort: string; out ARegistered: Boolean): Boolean;
begin
  Result := FRegistered.TryGetValue(LowerCase(AShort), ARegistered);
end;

procedure TPublicMemberVerdicts.AddRegistered(const AShort: string; ARegistered: Boolean);
begin
  FRegistered.AddOrSetValue(LowerCase(AShort), ARegistered);
end;

{ TPublicMemberFingerprint }

class function TPublicMemberFingerprint.Start: TPublicMemberFingerprint;
begin
  Result.FHash := UInt64($CBF29CE484222325);
  Result.FParts := 0;
  Result.FCacheable := True;
end;

// FNV-1a rechnet modulo 2^64: die Überlaufprüfung ist nur hier aus, danach wie vorher.
{$IFOPT Q+}{$DEFINE ATLAS_FINGERPRINT_OVERFLOW}{$Q-}{$ENDIF}
procedure TPublicMemberFingerprint.Add(const APart: string);
var
  mIndex: Integer;
begin
  for mIndex := 1 to Length(APart) do
  begin
    FHash := (FHash xor Ord(APart[mIndex])) * UInt64($100000001B3);
  end;
  // Trenner: "ab" + "c" ergibt nicht denselben Abdruck wie "a" + "bc".
  FHash := (FHash xor UInt64($FFFF)) * UInt64($100000001B3);
  Inc(FParts);
end;
{$IFDEF ATLAS_FINGERPRINT_OVERFLOW}{$Q+}{$UNDEF ATLAS_FINGERPRINT_OVERFLOW}{$ENDIF}

procedure TPublicMemberFingerprint.Add(AValue: Int64);
begin
  Add(IntToStr(AValue));
end;

procedure TPublicMemberFingerprint.AddFile(const AIndex: ISymbolIndex; const AFileName: string);
var
  mUnit: TUnitIndex;
begin
  Add(AFileName);
  if (AIndex = nil) or not AIndex.FindFile(AFileName, mUnit) then
  begin
    Add('?');
  end
  else if mUnit.Hash <> '' then
  begin
    Add(mUnit.Hash);
  end
  else if mUnit.Stamp <> 0 then
  begin
    Add(mUnit.Stamp);
  end
  else
  begin
    Spoil;
  end;
end;

procedure TPublicMemberFingerprint.AddInterface(const AUnit: TUnitIndex);
var
  mSymbol: TIndexSymbol;
begin
  Add(AUnit.UnitName);
  Add(string.Join(',', AUnit.InterfaceUses));
  for mSymbol in AUnit.Symbols do
  begin
    if mSymbol.InInterface and (mSymbol.FileName = '') then
    begin
      Add(Format('%d|%s|%s|%d|%s|%s|%s|%s|%s|%s|%s', [Ord(mSymbol.Kind), mSymbol.Container, mSymbol.Name,
        Ord(mSymbol.Visibility), mSymbol.TypeName, mSymbol.TypeArgs, string.Join(',', mSymbol.Ancestors),
        string.Join(',', mSymbol.ParamTypes), string.Join(',', mSymbol.Directives), mSymbol.Signature,
        mSymbol.Condition]));
    end;
  end;
end;

procedure TPublicMemberFingerprint.Spoil;
begin
  FCacheable := False;
end;

function TPublicMemberFingerprint.Value: string;
begin
  Result := '';
  if FCacheable then
  begin
    Result := IntToHex(Int64(FHash), 16) + '-' + IntToStr(FParts);
  end;
end;

end.
