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
