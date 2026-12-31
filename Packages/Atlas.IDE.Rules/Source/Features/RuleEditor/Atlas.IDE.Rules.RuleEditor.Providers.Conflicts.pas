/// <summary>IAtlasRuleConflicts über die Tabelle der Widersprüche und die Ablage der ignorierten.</summary>
/// <remarks>
/// Hinweis „Widerspruch mit einer Einstellung“ im Regel-Editor (#2612): Die bekannten Widersprüche hält
/// Atlas.IDE.Rules.RuleEditor.Internals.Conflicts, die je Einstellungsdatei ignorierten liegen lokal
/// (Atlas.IDE.Rules.RuleEditor.Internals.Ignored). Die Einstellungen liest der Aufrufer.</remarks>
unit Atlas.IDE.Rules.RuleEditor.Providers.Conflicts;

interface

uses
  Atlas.IDE.Rules.RuleEditor.Contract;

type
  /// <summary>Widersprüche mit der Ablage der ignorierten in einem Ordner.</summary>
  TAtlasRuleConflictProvider = class(TInterfacedObject, IAtlasRuleConflicts)
  private
    FFolder: string;
  public
    /// <summary>Ablage im lokalen Ordner des Benutzers.</summary>
    constructor Create; overload;
    /// <summary>Ablage im Ordner AFolder.</summary>
    constructor Create(const AFolder: string); overload;
    /// <inheritdoc/>
    function Find(const ARow: TAtlasRuleRow; const AConfigFile: string;
      const AReader: TAtlasRuleSettingReader): TAtlasRuleConflict;
    /// <inheritdoc/>
    function Ignore(const AConflict: TAtlasRuleConflict; const AConfigFile: string): Boolean;
  end;

implementation

uses
  Atlas.IDE.Rules.RuleEditor.Internals.Conflicts,
  Atlas.IDE.Rules.RuleEditor.Internals.Ignored;

{ TAtlasRuleConflictProvider }

constructor TAtlasRuleConflictProvider.Create;
begin
  Create(TAtlasIgnoredConflicts.Folder);
end;

constructor TAtlasRuleConflictProvider.Create(const AFolder: string);
begin
  inherited Create;
  FFolder := AFolder;
end;

function TAtlasRuleConflictProvider.Find(const ARow: TAtlasRuleRow; const AConfigFile: string;
  const AReader: TAtlasRuleSettingReader): TAtlasRuleConflict;
var
  mIgnored: TArray<string>;
begin
  mIgnored := TAtlasIgnoredConflicts.Load(FFolder, AConfigFile);
  Result := TAtlasRuleConflicts.Find(ARow, AReader,
    function(const AId: string): Boolean
    begin
      Result := TAtlasIgnoredConflicts.Contains(mIgnored, AId);
    end);
end;

function TAtlasRuleConflictProvider.Ignore(const AConflict: TAtlasRuleConflict; const AConfigFile: string): Boolean;
begin
  Result := TAtlasIgnoredConflicts.Add(FFolder, AConfigFile, AConflict.Id);
end;

end.
