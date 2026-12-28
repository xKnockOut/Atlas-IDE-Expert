/// <summary>Abschnitte von atlas.json, die Features selbst anmelden, und ihre Werte in TServerSettings.</summary>
/// <remarks>
/// Rolle Root: Ein Feature meldet in der Initialisierung seiner Unit den Abschnitt an, den es auswertet (Schlüssel,
/// Leser, Übernahme bei der Schichtung). TConfigurationParser liest ihn wie die eigenen Abschnitte, ohne Typ und
/// Vorgaben zu kennen; TConfigurationPart legt die Werte in TServerSettings.Parts ab und holt sie wieder.</remarks>
unit Atlas.Common.Configuration.Sections;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader;

type
  /// <summary>Zwei Features melden denselben Abschnitt an.</summary>
  EConfigurationSection = class(Exception);

  /// <summary>Angemeldete Abschnitte des Programms.</summary>
  TConfigurationSections = class
  private
    class var FSections: TArray<TConfigurationSection>;
  public
    /// <summary>Meldet ASection an; EConfigurationSection, wenn es ihren Schlüssel schon gibt. Nur in der
    /// Initialisierung einer Unit aufrufen: Lesen und Anmelden sind nicht gegeneinander gesperrt.</summary>
    class procedure Add(const ASection: TConfigurationSection); static;
    /// <summary>Alle angemeldeten Abschnitte in der Reihenfolge der Anmeldung.</summary>
    class function All: TArray<TConfigurationSection>; static;
  end;

  /// <summary>Liest den Wert AValue des Glieds AKey eines Abschnitts in dessen Werte.</summary>
  TConfigurationMemberRead<T: record> = procedure(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
    var AValues: T);

  /// <summary>Glied eines Abschnitts mit eigener Leseroutine.</summary>
  TConfigurationMember<T: record> = record
    Key: string;
    Read: TConfigurationMemberRead<T>;
    /// <summary>Glied AKey, das ARead liest.</summary>
    constructor Create(const AKey: string; ARead: TConfigurationMemberRead<T>);
  end;

  /// <summary>Werte T eines Abschnitts in TServerSettings.Parts. Ein abgelegter Stand ändert sich nie; Put ersetzt
  /// ihn, Kopien der Einstellungen behalten den alten.</summary>
  TConfigurationPart<T: record> = class(TInterfacedObject, IConfigurationPart)
  private
    FSection: string;
    FValue: T;
  public
    /// <summary>Stand AValue des Abschnitts ASection.</summary>
    constructor Create(const ASection: string; const AValue: T);
    /// <inheritdoc/>
    function Section: string;
    /// <summary>Werte des Abschnitts ASection aus ASettings; False ohne ihn. EInvalidCast, wenn er mit einem anderen
    /// Typ abgelegt ist.</summary>
    class function TryGet(const ASettings: TServerSettings; const ASection: string; out AValue: T): Boolean; static;
    /// <summary>Werte des Abschnitts ASection aus ASettings; ADefault, wenn keine Ebene ihn nennt.</summary>
    class function Get(const ASettings: TServerSettings; const ASection: string; const ADefault: T): T; static;
    /// <summary>Liest das Glied AIndex mit dem passenden Leser aus AMembers; False,
    /// wenn keiner den Namen kennt.</summary>
    class function ReadMember(AReader: TConfigurationReader; ANode: TJsonNode; AIndex: Integer;
      const AMembers: array of TConfigurationMember<T>; var AValues: T): Boolean; static;
    /// <summary>Liest das Objekt ANode des Abschnitts ASection in AValues: Schalter aus AFlags, feste Werte aus
    /// AChoices, übrige Glieder aus AMembers; andere Schlüssel meldet es als unbekannt.</summary>
    class procedure Read(AReader: TConfigurationReader; ANode: TJsonNode; const ASection: string;
      const AFlags: array of TFlagOption; const AChoices: array of TChoiceOption;
      const AMembers: array of TConfigurationMember<T>; var AValues: T); static;
    /// <summary>Legt AValue als Abschnitt ASection in ASettings ab.</summary>
    class procedure Put(var ASettings: TServerSettings; const ASection: string; const AValue: T); static;
    /// <summary>Werte des Abschnitts.</summary>
    property Value: T read FValue;
  end;

implementation

{ TConfigurationSections }

class procedure TConfigurationSections.Add(const ASection: TConfigurationSection);
var
  mSection: TConfigurationSection;
begin
  for mSection in FSections do
  begin
    if mSection.Section = ASection.Section then
    begin
      raise EConfigurationSection.CreateFmt('Section "%s" is already registered', [ASection.Section]);
    end;
  end;
  FSections := FSections + [ASection];
end;

class function TConfigurationSections.All: TArray<TConfigurationSection>;
begin
  Result := FSections;
end;

{ TConfigurationMember<T> }

constructor TConfigurationMember<T>.Create(const AKey: string; ARead: TConfigurationMemberRead<T>);
begin
  Key := AKey;
  Read := ARead;
end;

{ TConfigurationPart<T> }

constructor TConfigurationPart<T>.Create(const ASection: string; const AValue: T);
begin
  inherited Create;
  FSection := ASection;
  FValue := AValue;
end;

function TConfigurationPart<T>.Section: string;
begin
  Result := FSection;
end;

class function TConfigurationPart<T>.TryGet(const ASettings: TServerSettings; const ASection: string;
  out AValue: T): Boolean;
var
  mPart: IConfigurationPart;
begin
  for mPart in ASettings.Parts do
  begin
    if mPart.Section = ASection then
    begin
      AValue := (mPart as TConfigurationPart<T>).Value;
      Exit(True);
    end;
  end;
  AValue := Default(T);
  Result := False;
end;

class function TConfigurationPart<T>.Get(const ASettings: TServerSettings; const ASection: string;
  const ADefault: T): T;
var
  mValue: T;
begin
  Result := ADefault;
  if TryGet(ASettings, ASection, mValue) then
  begin
    Result := mValue;
  end;
end;

class function TConfigurationPart<T>.ReadMember(AReader: TConfigurationReader; ANode: TJsonNode; AIndex: Integer;
  const AMembers: array of TConfigurationMember<T>; var AValues: T): Boolean;
var
  mMember: TConfigurationMember<T>;
begin
  Result := False;
  for mMember in AMembers do
  begin
    if mMember.Key = ANode.Keys[AIndex] then
    begin
      mMember.Read(AReader, ANode[AIndex], mMember.Key, AValues);
      Exit(True);
    end;
  end;
end;

class procedure TConfigurationPart<T>.Read(AReader: TConfigurationReader; ANode: TJsonNode; const ASection: string;
  const AFlags: array of TFlagOption; const AChoices: array of TChoiceOption;
  const AMembers: array of TConfigurationMember<T>; var AValues: T);
var
  mIndex: Integer;
begin
  if not AReader.ExpectObject(ANode, ASection) then
  begin
    Exit;
  end;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    if not AReader.ReadFlag(ANode, mIndex, AFlags) and not AReader.ReadChoice(ANode, mIndex, ASection, AChoices) and
      not ReadMember(AReader, ANode, mIndex, AMembers, AValues) then
    begin
      AReader.ReportUnknown(ANode, mIndex, ASection);
    end;
  end;
end;

class procedure TConfigurationPart<T>.Put(var ASettings: TServerSettings; const ASection: string; const AValue: T);
var
  mParts: TArray<IConfigurationPart>;
  mPart: IConfigurationPart;
  mCount: Integer;
begin
  // Neues Array: Kopien von TServerSettings teilen sich das alte.
  SetLength(mParts, Length(ASettings.Parts) + 1);
  mCount := 0;
  for mPart in ASettings.Parts do
  begin
    if mPart.Section <> ASection then
    begin
      mParts[mCount] := mPart;
      Inc(mCount);
    end;
  end;
  mPart := TConfigurationPart<T>.Create(ASection, AValue);
  mParts[mCount] := mPart;
  SetLength(mParts, mCount + 1);
  ASettings.Parts := mParts;
end;

end.
