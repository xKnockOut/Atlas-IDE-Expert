/// <summary>Werte der Einstellungen, die einem Modul gehören: nach Namen mitgetragen, ohne ihre Bedeutung zu kennen.
/// </summary>
/// <remarks>
/// Einstellungen eines Moduls stehen als Felder nur in dessen eigener Unit (z. B. Atlas.IDE.Welcome.Shell.Settings).
/// TAtlasPluginSettings trägt sie hier nach Registry-Namen mit, damit Speichern, Stände, Export, Schnellschalter und
/// der Abgleich zweier IDEs sie wie alle anderen behandeln, auch solange das Modul fehlt.
/// Welche Namen das sind, ergibt sich aus dem Katalog: alle Plugin-Einstellungen, die kein Bereich von
/// TAtlasPluginSettings selbst liest. Art und Vorgabe stehen im Schema; eine neue Einstellung eines Moduls ändert
/// also nur das Schema und das Modul.
/// Grenzen und Schreibweisen kennt nur das Modul: Es meldet seine Prüfung mit TAtlasModuleValueRules.Add an.
/// </remarks>
unit Atlas.Plugin.Settings.ModuleValues;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Settings.Exchange;

type
  /// <summary>Ein mitgetragener Wert; welches Feld gilt, sagt die Art im Katalog.</summary>
  TAtlasModuleValue = record
    /// <summary>Zahl bzw. Wahrheitswert (0/1).</summary>
    Number: Integer;
    /// <summary>Text, auch JSON-Text einer Liste oder eines Objekts.</summary>
    Text: string;
  end;

  /// <summary>Werte aller Einstellungen, die Modulen gehören. Eine Zuweisung ist eine eigene Kopie: Write ändert nie
  /// die Werte anderer Kopien.</summary>
  TAtlasModuleValues = record
  private
    FValues: TArray<TAtlasModuleValue>;
  public
    /// <summary>Vorgaben aus dem Katalog.</summary>
    class function Defaults: TAtlasModuleValues; static;
    /// <summary>Registry-Namen aller mitgetragenen Werte in Katalogreihenfolge.</summary>
    class function Names: TArray<string>; static;
    /// <summary>Woher die Namen kommen, die TAtlasPluginSettings selbst liest; setzt dessen Unit einmal beim Laden.
    /// </summary>
    class procedure UseBuiltIn(const ANames: TFunc<TArray<string>>); static;
    /// <summary>Teilen sich beide Kopien dieselben Werte? False heißt nur: nicht erkennbar gleich.</summary>
    function SharesWith(const AOther: TAtlasModuleValues): Boolean;
    /// <summary>Alle Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
    /// <summary>Liest die Werte von jetzt; spätere Änderungen sieht das Ergebnis nicht. Ein Name, der nicht
    /// mitgetragen wird, behält den Wert des Aufrufers.</summary>
    function Reader: TAtlasSettingsExchange;
    /// <summary>AWrite schreibt über den übergebenen Zugang; Namen, die nicht mitgetragen werden, entfallen.
    /// </summary>
    procedure Write(const AWrite: TProc<TAtlasSettingsExchange>);
  end;

  /// <summary>Prüfung eines Moduls: bringt seine Werte in ihre Grenzen und lässt die übrigen stehen.</summary>
  TAtlasNormalizeModuleValues = reference to procedure(var AValues: TAtlasModuleValues);

  /// <summary>Angemeldete Prüfungen der Module.</summary>
  TAtlasModuleValueRules = class
  public
    /// <summary>ANormalize gilt bis zum Lösen der Anmeldung; sie gehört in den Scope des Moduls.</summary>
    class function Add(const ANormalize: TAtlasNormalizeModuleValues): IAtlasRegistration; static;
    /// <summary>Alle angemeldeten Prüfungen auf AValues anwenden.</summary>
    class procedure Apply(var AValues: TAtlasModuleValues); static;
  end;

implementation

uses
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Plugin.Registration,
  Atlas.Plugin.Settings.Catalog;

type
  /// <summary>Namen, Arten und Vorgaben der mitgetragenen Werte; nach dem Anlegen unverändert.</summary>
  TModuleValueLayout = class
  private
    FIndex: TDictionary<string, Integer>;
    FNames: TArray<string>;
    FKinds: TArray<TAtlasSettingKind>;
    FDefaults: TArray<TAtlasModuleValue>;
    /// <summary>Den Katalogeintrag AEntry anhängen.</summary>
    procedure Append(const AEntry: TAtlasCatalogEntry);
  public
    /// <summary>Alle Plugin-Einträge von ACatalog außer ABuiltIn.</summary>
    constructor Create(ACatalog: TAtlasSettingsCatalog; const ABuiltIn: TArray<string>);
    destructor Destroy; override;
    /// <summary>Stelle des Werts AName; -1, wenn er nicht mitgetragen wird oder kein Text (AText) bzw. keine Zahl
    /// ist.</summary>
    function IndexOf(const AName: string; AText: Boolean): Integer;
    /// <summary>Namen in Katalogreihenfolge.</summary>
    property Names: TArray<string> read FNames;
    /// <summary>Arten, Stelle wie Names.</summary>
    property Kinds: TArray<TAtlasSettingKind> read FKinds;
    /// <summary>Vorgaben, Stelle wie Names.</summary>
    property Defaults: TArray<TAtlasModuleValue> read FDefaults;
  end;

  /// <summary>Anmeldung einer Prüfung.</summary>
  TRuleRegistration = class(TAtlasRegistration)
  protected
    /// <summary>Nimmt die Prüfung aus der Liste.</summary>
    procedure DoRevoke; override;
  end;

var
  /// <summary>Quelle der Namen, die TAtlasPluginSettings selbst liest.</summary>
  GBuiltIn: TFunc<TArray<string>>;
  /// <summary>Beim ersten Gebrauch angelegt, frei in der Finalisierung.</summary>
  GLayout: TModuleValueLayout;
  /// <summary>Angemeldete Prüfungen; frei in der Finalisierung.</summary>
  GRules: TAtlasListenerList<TAtlasNormalizeModuleValues>;

/// <summary>Vorgabe aus dem Schema als Wert.</summary>
function DefaultOf(const AEntry: TAtlasCatalogEntry): TAtlasModuleValue;
begin
  Result := Default(TAtlasModuleValue);
  case AEntry.Kind of
    akBoolean:
      Result.Number := BoolValue(SameText(AEntry.DefaultJson, 'true'));
    akInteger:
      Result.Number := StrToIntDef(AEntry.DefaultJson, 0);
    akString:
      Result.Text := TAtlasJsonValues.Display(AEntry.DefaultJson);
    akJson:
      Result.Text := AEntry.DefaultJson;
  end;
end;

/// <summary>Gemeinsame Aufteilung, beim ersten Aufruf aus dem Katalog.</summary>
function Layout: TModuleValueLayout;
var
  mCreated: TModuleValueLayout;
  mBuiltIn: TArray<string>;
begin
  Result := GLayout;
  if Result <> nil then
  begin
    Exit;
  end;
  mBuiltIn := nil;
  if Assigned(GBuiltIn) then
  begin
    mBuiltIn := GBuiltIn();
  end;
  mCreated := TModuleValueLayout.Create(TAtlasSettingsCatalog.Shared, mBuiltIn);
  // Kamen zwei Threads gleichzeitig, gilt die erste; die zweite geht wieder.
  Result := TInterlocked.CompareExchange<TModuleValueLayout>(GLayout, mCreated, nil);
  if Result = nil then
  begin
    Result := mCreated;
  end
  else
  begin
    mCreated.Free;
  end;
end;

{ TModuleValueLayout }

constructor TModuleValueLayout.Create(ACatalog: TAtlasSettingsCatalog; const ABuiltIn: TArray<string>);
var
  mBuiltIn: TDictionary<string, Boolean>;
  mName: string;
  mEntry: TAtlasCatalogEntry;
  mIndex: Integer;
begin
  inherited Create;
  FIndex := TDictionary<string, Integer>.Create;
  mBuiltIn := TDictionary<string, Boolean>.Create;
  try
    for mName in ABuiltIn do
    begin
      mBuiltIn.AddOrSetValue(LowerCase(mName), True);
    end;
    for mIndex := 0 to ACatalog.Count - 1 do
    begin
      mEntry := ACatalog[mIndex];
      if (mEntry.Source = asPlugin) and not mBuiltIn.ContainsKey(LowerCase(mEntry.Name)) then
      begin
        Append(mEntry);
      end;
    end;
  finally
    mBuiltIn.Free;
  end;
end;

destructor TModuleValueLayout.Destroy;
begin
  FIndex.Free;
  inherited;
end;

procedure TModuleValueLayout.Append(const AEntry: TAtlasCatalogEntry);
begin
  FIndex.AddOrSetValue(LowerCase(AEntry.Name), Length(FNames));
  FNames := FNames + [AEntry.Name];
  FKinds := FKinds + [AEntry.Kind];
  FDefaults := FDefaults + [DefaultOf(AEntry)];
end;

function TModuleValueLayout.IndexOf(const AName: string; AText: Boolean): Integer;
begin
  if not FIndex.TryGetValue(LowerCase(AName), Result) then
  begin
    Result := -1;
  end
  else if (FKinds[Result] in [akString, akJson]) <> AText then
  begin
    Result := -1;
  end;
end;

{ TRuleRegistration }

procedure TRuleRegistration.DoRevoke;
begin
  GRules.Remove(Self);
end;

{ TAtlasModuleValueRules }

class function TAtlasModuleValueRules.Add(const ANormalize: TAtlasNormalizeModuleValues): IAtlasRegistration;
begin
  Result := GRules.Add(ANormalize, '', TRuleRegistration.Create);
end;

class procedure TAtlasModuleValueRules.Apply(var AValues: TAtlasModuleValues);
var
  mValues: TAtlasModuleValues;
begin
  mValues := AValues;
  GRules.Visit(
    procedure(ANormalize: TAtlasNormalizeModuleValues; AOwnerId: string)
    begin
      ANormalize(mValues);
    end);
  AValues := mValues;
end;

{ TAtlasModuleValues }

class procedure TAtlasModuleValues.UseBuiltIn(const ANames: TFunc<TArray<string>>);
begin
  GBuiltIn := ANames;
end;

class function TAtlasModuleValues.Defaults: TAtlasModuleValues;
begin
  Result.FValues := Layout.Defaults;
end;

class function TAtlasModuleValues.Names: TArray<string>;
begin
  Result := Copy(Layout.Names);
end;

function TAtlasModuleValues.SharesWith(const AOther: TAtlasModuleValues): Boolean;
begin
  // Write und Exchange legen ein eigenes Array an: Dasselbe Array heißt dieselben Werte.
  Result := (FValues <> nil) and (Pointer(FValues) = Pointer(AOther.FValues));
end;

procedure TAtlasModuleValues.Exchange(const AIo: TAtlasSettingsExchange);
var
  mLayout: TModuleValueLayout;
  mIndex: Integer;
  mFlag: Boolean;
begin
  mLayout := Layout;
  if FValues = nil then
  begin
    FValues := mLayout.Defaults;
  end;
  FValues := Copy(FValues);
  for mIndex := 0 to High(FValues) do
  begin
    case mLayout.Kinds[mIndex] of
      akBoolean:
        begin
          mFlag := FValues[mIndex].Number <> 0;
          AIo.Flag(mLayout.Names[mIndex], mFlag);
          FValues[mIndex].Number := BoolValue(mFlag);
        end;
      akInteger:
        AIo.Number(mLayout.Names[mIndex], FValues[mIndex].Number);
    else
      AIo.Text(mLayout.Names[mIndex], FValues[mIndex].Text);
    end;
  end;
end;

function TAtlasModuleValues.Reader: TAtlasSettingsExchange;
var
  mValues: TArray<TAtlasModuleValue>;
  mIo: TAtlasSettingsIo;
begin
  mValues := FValues;
  if mValues = nil then
  begin
    mValues := Layout.Defaults;
  end;
  mIo := Default(TAtlasSettingsIo);
  mIo.ReadInteger :=
    function(const AName: string; ADefault: Integer): Integer
    var
      Index: Integer;
    begin
      Result := ADefault;
      Index := Layout.IndexOf(AName, False);
      if Index >= 0 then
      begin
        Result := mValues[Index].Number;
      end;
    end;
  mIo.ReadString :=
    function(const AName, ADefault: string): string
    var
      Index: Integer;
    begin
      Result := ADefault;
      Index := Layout.IndexOf(AName, True);
      if Index >= 0 then
      begin
        Result := mValues[Index].Text;
      end;
    end;
  Result := TAtlasSettingsExchange.Reader(mIo);
end;

procedure TAtlasModuleValues.Write(const AWrite: TProc<TAtlasSettingsExchange>);
var
  mValues: TArray<TAtlasModuleValue>;
  mIo: TAtlasSettingsIo;
begin
  mValues := FValues;
  if mValues = nil then
  begin
    mValues := Layout.Defaults;
  end;
  // Eigenes Array: Andere Kopien der Einstellungen teilen sich das bisherige.
  mValues := Copy(mValues);
  mIo := Default(TAtlasSettingsIo);
  mIo.WriteInteger :=
    procedure(const AName: string; AValue: Integer)
    var
      Index: Integer;
    begin
      Index := Layout.IndexOf(AName, False);
      if Index >= 0 then
      begin
        mValues[Index].Number := AValue;
      end;
    end;
  mIo.WriteString :=
    procedure(const AName, AValue: string)
    var
      Index: Integer;
    begin
      Index := Layout.IndexOf(AName, True);
      if Index >= 0 then
      begin
        mValues[Index].Text := AValue;
      end;
    end;
  AWrite(TAtlasSettingsExchange.Writer(mIo));
  FValues := mValues;
end;

initialization
  GRules := TAtlasListenerList<TAtlasNormalizeModuleValues>.Create;

finalization
  FreeAndNil(GRules);
  FreeAndNil(GLayout);
  GBuiltIn := nil;

end.
