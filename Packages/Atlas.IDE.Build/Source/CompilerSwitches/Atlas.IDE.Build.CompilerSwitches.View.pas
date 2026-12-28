/// <summary>Kern des Fensters „Compiler-Schalter“ ohne VCL und Open Tools API: Antwort von atlas/compilerSwitches lesen
/// und Cursorbewegungen entprellen.</summary>
/// <remarks>
/// Fenster „Compiler-Schalter“ (#558), Kern ohne VCL und Open Tools API:
///   - TAtlasCompilerSwitchReader liest die Antwort von atlas/compilerSwitches
///     (Lsp.CompilerSwitches) in Zeilen je Abschnitt: Schalter
///     (R, Q, O, C, I, A, D, L), Hinweise und Warnungen (HINTS, WARNINGS, einzelne
///     Warnungen), bedingte Symbole und Ziel (Plattform, Konfiguration).
///   - Je Zeile Wert, Stand der .dproj, Abweichung und Herkunft; mit Datei und
///     Zeile springt ein Doppelklick zur Direktive, mit Projektoption öffnet er
///     die Projektoptionen.
///   - TAtlasSwitchFollow entprellt die Cursorbewegung: Erst DelayMs nach der
///     letzten Änderung von Datei, Zeile oder Spalte fragt Atlas den Server.</remarks>
unit Atlas.IDE.Build.CompilerSwitches.View;

interface

uses
  System.Generics.Collections,
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Build.CompilerSwitches.Contract;

type
  TAtlasCompilerSwitchReader = record
  public
    /// <summary>Antwort von atlas/compilerSwitches; False bei null oder unlesbarer Antwort.</summary>
    class function FromJson(const AValue: TJSONValue; out AView: TAtlasCompilerSwitchView): Boolean; static;
    /// <summary>Kern für die IDE-Seite: neue Entprellung und FromJson.</summary>
    class function Logic: TAtlasCompilerSwitchesLogic; static;
  end;

  /// <summary>Entprellt die Cursorbewegung (#558: 150 ms). Zeiten in ms (GetTickCount64).</summary>
  TAtlasSwitchFollow = class(TInterfacedObject, IAtlasSwitchFollow)
  public const
    cDelayMs = 150;
  private
    FFileName: string;
    FLine: Integer;
    FCharacter: Integer;
    FChangedAt: UInt64;
    FPending: Boolean;
    FImmediate: Boolean;
    /// <inheritdoc/>
    function GetFileName: string;
    /// <inheritdoc/>
    function GetLine: Integer;
    /// <inheritdoc/>
    function GetCharacter: Integer;
  public
    /// <summary>Legt die Entprellung ohne Position an (Zeile und Spalte -1).</summary>
    constructor Create;
    /// <inheritdoc/>
    function Moved(const AFileName: string; ALine, ACharacter: Integer; ANow: UInt64): Boolean;
    /// <summary>Seit DelayMs ruhig und noch nicht abgefragt: True und ab dann nicht mehr fällig.</summary>
    function Due(ANow: UInt64): Boolean;
    /// <inheritdoc/>
    procedure Invalidate;
    /// <inheritdoc/>
    property FileName: string read GetFileName;
    /// <inheritdoc/>
    property Line: Integer read GetLine;
    /// <inheritdoc/>
    property Character: Integer read GetCharacter;
  end;

implementation

uses
  Atlas.Text.PathKeys;

const
  cOriginKinds: array[TAtlasSwitchOriginKind] of string = ('default', 'project', 'directive', 'include');

function KindOf(const AText: string): TAtlasSwitchOriginKind;
var
  mKind: TAtlasSwitchOriginKind;
begin
  Result := TAtlasSwitchOriginKind.Default;
  for mKind := Low(TAtlasSwitchOriginKind) to High(TAtlasSwitchOriginKind) do
  begin
    if cOriginKinds[mKind] = AText then
    begin
      Result := mKind;
    end;
  end;
end;

function RowOf(ASection: TAtlasSwitchSection; AEntry: TJSONObject): TAtlasSwitchRow;
var
  mOrigin: TJSONObject;
begin
  Result := Default(TAtlasSwitchRow);
  Result.Section := ASection;
  Result.Line := -1;
  Result.Name := AEntry.GetValue<string>('name', '');
  Result.LongName := AEntry.GetValue<string>('longName', '');
  Result.Value := AEntry.GetValue<string>('value', '');
  Result.ProjectValue := AEntry.GetValue<string>('projectValue', '');
  Result.Deviates := AEntry.GetValue<Boolean>('deviates', False);
  if AEntry.TryGetValue<TJSONObject>('origin', mOrigin) then
  begin
    Result.Kind := KindOf(mOrigin.GetValue<string>('kind', ''));
    Result.OriginText := mOrigin.GetValue<string>('text', '');
    Result.FileName := mOrigin.GetValue<string>('file', '');
    Result.Line := mOrigin.GetValue<Integer>('line', -1);
  end;
end;

procedure AddRows(var ARows: TAtlasSwitchRows; ASection: TAtlasSwitchSection; const AObject: TJSONObject;
  const AName: string);
var
  mValue: TJSONValue;
  mItem: TJSONValue;
begin
  mValue := AObject.GetValue(AName);
  if mValue is TJSONObject then
  begin
    ARows := ARows + [RowOf(ASection, TJSONObject(mValue))];
  end
  else if mValue is TJSONArray then
  begin
    for mItem in TJSONArray(mValue) do
    begin
      if mItem is TJSONObject then
      begin
        ARows := ARows + [RowOf(ASection, TJSONObject(mItem))];
      end;
    end;
  end;
end;

function TargetRow(const AName, AValue: string): TAtlasSwitchRow;
begin
  Result := Default(TAtlasSwitchRow);
  Result.Section := TAtlasSwitchSection.Target;
  Result.Name := AName;
  Result.Value := AValue;
  Result.ProjectValue := AValue;
  Result.Kind := TAtlasSwitchOriginKind.Project;
  Result.Line := -1;
end;

{ TAtlasCompilerSwitchReader }

class function TAtlasCompilerSwitchReader.FromJson(const AValue: TJSONValue;
  out AView: TAtlasCompilerSwitchView): Boolean;
var
  mRoot: TJSONObject;
begin
  AView := Default(TAtlasCompilerSwitchView);
  Result := AValue is TJSONObject;
  if not Result then
  begin
    Exit;
  end;
  mRoot := TJSONObject(AValue);
  AView.Configuration := mRoot.GetValue<string>('configuration', '');
  AView.Platform := mRoot.GetValue<string>('platform', '');
  AView.HasProject := mRoot.GetValue<Boolean>('hasProject', False);
  AView.Summary := mRoot.GetValue<string>('summary', '');
  AddRows(AView.Rows, TAtlasSwitchSection.Switches, mRoot, 'switches');
  AddRows(AView.Rows, TAtlasSwitchSection.Messages, mRoot, 'hints');
  AddRows(AView.Rows, TAtlasSwitchSection.Messages, mRoot, 'warnings');
  AddRows(AView.Rows, TAtlasSwitchSection.Messages, mRoot, 'warns');
  AddRows(AView.Rows, TAtlasSwitchSection.Defines, mRoot, 'defines');
  if AView.HasProject then
  begin
    AView.Rows := AView.Rows + [TargetRow('platform', AView.Platform)];
    AView.Rows := AView.Rows + [TargetRow('configuration', AView.Configuration)];
  end;
end;

class function TAtlasCompilerSwitchReader.Logic: TAtlasCompilerSwitchesLogic;
begin
  Result := Default(TAtlasCompilerSwitchesLogic);
  Result.Follow := TAtlasSwitchFollow.Create;
  Result.Read :=
    function(const AValue: TJSONValue; out AView: TAtlasCompilerSwitchView): Boolean
    begin
      Result := TAtlasCompilerSwitchReader.FromJson(AValue, AView);
    end;
end;

{ TAtlasSwitchFollow }

constructor TAtlasSwitchFollow.Create;
begin
  inherited Create;
  FLine := -1;
  FCharacter := -1;
end;

function TAtlasSwitchFollow.Moved(const AFileName: string; ALine, ACharacter: Integer; ANow: UInt64): Boolean;
begin
  Result := not TPathKeys.Same(AFileName, FFileName) or (ALine <> FLine) or (ACharacter <> FCharacter);
  if not Result then
  begin
    Exit;
  end;
  FFileName := AFileName;
  FLine := ALine;
  FCharacter := ACharacter;
  FChangedAt := ANow;
  FPending := True;
end;

function TAtlasSwitchFollow.Due(ANow: UInt64): Boolean;
begin
  Result := FPending and (FImmediate or (ANow < FChangedAt) or (ANow - FChangedAt >= cDelayMs));
  if Result then
  begin
    FPending := False;
    FImmediate := False;
  end;
end;

procedure TAtlasSwitchFollow.Invalidate;
begin
  FPending := True;
  FImmediate := True;
end;

function TAtlasSwitchFollow.GetFileName: string;
begin
  Result := FFileName;
end;

function TAtlasSwitchFollow.GetLine: Integer;
begin
  Result := FLine;
end;

function TAtlasSwitchFollow.GetCharacter: Integer;
begin
  Result := FCharacter;
end;

end.
