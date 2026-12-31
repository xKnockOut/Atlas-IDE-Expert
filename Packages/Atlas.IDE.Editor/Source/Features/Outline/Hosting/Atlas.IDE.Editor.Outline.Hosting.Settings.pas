/// <summary>Einstellungen der Gliederung (outline.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Outline.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings,
  Atlas.Plugin.Settings.Values;

type
  /// <summary>Einstellungen: Gliederung.</summary>
  TAtlasOutlineValues = record
    /// <summary>Eintrag am Cursor hervorheben (#537, outline.followCursor).</summary>
    OutlineFollowCursor: Boolean;
    /// <summary>Bedingung des aktiven {$IFDEF}-Zweigs hinter dem Eintrag (#845, outline.conditions).</summary>
    OutlineConditions: Boolean;
    /// <summary>Geerbte Mitglieder je Vorfahr unter den Typen (#2581, outline.inherited).</summary>
    OutlineInherited: Boolean;
    /// <summary>Mitglieder in der Gliederung durch Ziehen und Strg+Alt+↑/↓ umordnen (#2373, outline.dragMembers).
    /// </summary>
    OutlineDragMembers: Boolean;
    /// <summary>Punkt vor neuen und geänderten Einträgen und Filter „Nur geänderte“ (#2576, outline.changeMarks).
    /// </summary>
    OutlineChangeMarks: Boolean;
    /// <summary>Befundzahlen an Routinen in der Strukturansicht (#2655, outline.structureView.findings).</summary>
    OutlineStructureViewFindings: Boolean;
  end;

  /// <summary>Zugang zu TAtlasOutlineValues.</summary>
  TAtlasOutlineSettings = class(TAtlasModuleSettings<TAtlasOutlineValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasOutlineValues; const AIo: TAtlasSettingsExchange); override;
    /// <summary>Speichert die Sortierung AName (outline.sort); sie gehört dem Plugin, weil auch andere sie lesen.
    /// </summary>
    class procedure StoreSort(const AName: string); static;
  end;

implementation

uses
  Atlas.Plugin.Settings.Access;

{ TAtlasOutlineSettings }

class procedure TAtlasOutlineSettings.Exchange(var AValues: TAtlasOutlineValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('OutlineFollowCursor', AValues.OutlineFollowCursor);
  AIo.Flag('OutlineConditions', AValues.OutlineConditions);
  AIo.Flag('OutlineInherited', AValues.OutlineInherited);
  AIo.Flag('OutlineDragMembers', AValues.OutlineDragMembers);
  AIo.Flag('OutlineChangeMarks', AValues.OutlineChangeMarks);
  AIo.Flag('OutlineStructureViewFindings', AValues.OutlineStructureViewFindings);
end;

class procedure TAtlasOutlineSettings.StoreSort(const AName: string);
var
  mNext: TAtlasPluginSettings;
begin
  mNext := TAtlasSettings.Stored;
  mNext.OutlineSort := AName;
  TAtlasSettings.Update(mNext);
end;

end.
