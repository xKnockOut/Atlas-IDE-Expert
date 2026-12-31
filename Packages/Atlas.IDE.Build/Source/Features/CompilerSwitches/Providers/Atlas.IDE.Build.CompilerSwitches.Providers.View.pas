/// <summary>Kern des Fensters „Compiler-Schalter“ ohne VCL und Open Tools API: Antwort von atlas/compilerSwitches lesen
/// und die Entprellung der Cursorbewegung liefern.</summary>
/// <remarks>
/// Fenster „Compiler-Schalter“ (#558), Kern ohne VCL und Open Tools API:
///   - TAtlasCompilerSwitchReader liest die Antwort von atlas/compilerSwitches
///     (Lsp.Adapters.CompilerSwitches) in Zeilen je Abschnitt: Schalter
///     (R, Q, O, C, I, A, D, L), Hinweise und Warnungen (HINTS, WARNINGS, einzelne
///     Warnungen), bedingte Symbole und Ziel (Plattform, Konfiguration).
///   - Je Zeile Wert, Stand der .dproj, Abweichung und Herkunft; mit Datei und
///     Zeile springt ein Doppelklick zur Direktive, mit Projektoption öffnet er
///     die Projektoptionen.</remarks>
unit Atlas.IDE.Build.CompilerSwitches.Providers.View;

interface

uses
  System.Generics.Collections,
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Build.CompilerSwitches.Contract;

type
  TAtlasCompilerSwitchReader = class(TInterfacedObject, IAtlasCompilerSwitchesLogic)
  public
    /// <inheritdoc/>
    function NewFollow: IAtlasSwitchFollow;
    /// <inheritdoc/>
    function Read(const AValue: TJSONValue; out AView: TAtlasCompilerSwitchView): Boolean;
  end;

implementation

uses
  Atlas.IDE.Build.CompilerSwitches.Internals.Follow;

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

function TAtlasCompilerSwitchReader.Read(const AValue: TJSONValue;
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

function TAtlasCompilerSwitchReader.NewFollow: IAtlasSwitchFollow;
begin
  Result := TAtlasSwitchFollow.Create;
end;

end.
