/// <summary>Rechnet die Pfadlisten der IDE in Ebenen des Pfad-Editors (#781) um.</summary>
/// <remarks>Beschriftung, Gegenstücke und die Werte für $(…) je Ebene; ohne Open Tools API. Den Namen der Basis reicht
/// Hosting als Funktion herein, damit er der jetzigen Sprache folgt.</remarks>
unit Atlas.IDE.Build.PathEditor.Providers.Levels;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Framework.Paths.Contract,
  Atlas.IDE.Build.PathEditor.Contract;

type
  /// <summary>Die Ebenen des Such- und des Bibliothekspfads.</summary>
  TAtlasPathLevelLogic = class(TInterfacedObject, IAtlasPathLevelLogic)
  private
    FBaseText: TFunc<string>;
    /// <summary>„Basis“ oder der Name der Konfiguration, bei einer Plattformebene mit Plattform dahinter.</summary>
    function CaptionOf(const AValue: TAtlasPathLevelValue): string;
  public
    /// <summary>ABaseText liefert den Namen der Ebene Basis.</summary>
    constructor Create(const ABaseText: TFunc<string>);
    /// <inheritdoc/>
    function SearchLevels(const AValues: TArray<TAtlasPathLevelValue>): TAtlasPathLevels;
    /// <inheritdoc/>
    function LibraryLevels(const AValues: TArray<TAtlasPathLevelValue>; const AActivePlatform: string;
      out AActive: Integer): TAtlasPathLevels;
    /// <inheritdoc/>
    function MacroScope(const ALevel: TAtlasPathLevel; const AProject: TAtlasPathMacroScope): TAtlasPathMacroScope;
  end;

implementation

uses
  Atlas.IDE.Build.Framework.Paths.List;

const
  /// <summary>Gruppe der Gegenstücke: Konfigurationen (je Plattform) bzw. Plattformen des Bibliothekspfads.</summary>
  cConfigGroup = 'cfg:';
  cLibraryGroup = 'lib';
  cCaptionSeparator = ' · ';

{ TAtlasPathLevelLogic }

constructor TAtlasPathLevelLogic.Create(const ABaseText: TFunc<string>);
begin
  inherited Create;
  FBaseText := ABaseText;
end;

function TAtlasPathLevelLogic.CaptionOf(const AValue: TAtlasPathLevelValue): string;
begin
  if AValue.IsBase then
  begin
    Result := FBaseText();
  end
  else
  begin
    Result := AValue.Config;
  end;
  if AValue.Platform <> '' then
  begin
    Result := Result + cCaptionSeparator + AValue.Platform;
  end;
end;

function TAtlasPathLevelLogic.SearchLevels(const AValues: TArray<TAtlasPathLevelValue>): TAtlasPathLevels;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AValues));
  for mIndex := 0 to High(AValues) do
  begin
    Result[mIndex].Caption := CaptionOf(AValues[mIndex]);
    Result[mIndex].IsBase := AValues[mIndex].IsBase;
    Result[mIndex].Config := AValues[mIndex].Config;
    Result[mIndex].Platform := AValues[mIndex].Platform;
    // Konfigurationen derselben Plattform sind Gegenstücke (Debug und Release), die Basis hat keine.
    if not AValues[mIndex].IsBase then
    begin
      Result[mIndex].Group := cConfigGroup + AValues[mIndex].Platform;
    end;
    Result[mIndex].Entries := TAtlasPathList.Split(AValues[mIndex].Value);
  end;
end;

function TAtlasPathLevelLogic.LibraryLevels(const AValues: TArray<TAtlasPathLevelValue>;
  const AActivePlatform: string; out AActive: Integer): TAtlasPathLevels;
var
  mIndex: Integer;
begin
  AActive := 0;
  Result := nil;
  SetLength(Result, Length(AValues));
  for mIndex := 0 to High(AValues) do
  begin
    Result[mIndex].Caption := AValues[mIndex].Platform;
    Result[mIndex].Platform := AValues[mIndex].Platform;
    Result[mIndex].Group := cLibraryGroup;
    Result[mIndex].Entries := TAtlasPathList.Split(AValues[mIndex].Value);
    if SameText(AValues[mIndex].Platform, AActivePlatform) then
    begin
      AActive := mIndex;
    end;
  end;
end;

function TAtlasPathLevelLogic.MacroScope(const ALevel: TAtlasPathLevel;
  const AProject: TAtlasPathMacroScope): TAtlasPathMacroScope;
begin
  Result := AProject;
  if ALevel.Platform <> '' then
  begin
    Result.Platform := ALevel.Platform;
  end;
  if ALevel.Config <> '' then
  begin
    Result.Config := ALevel.Config;
  end;
end;

end.
