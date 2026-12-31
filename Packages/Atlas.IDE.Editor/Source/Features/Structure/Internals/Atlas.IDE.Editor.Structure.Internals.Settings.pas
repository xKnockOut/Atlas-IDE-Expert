/// <summary>Einstellungen der angehefteten Zeilen (stickyScroll.*): welche Blöcke, die nur dieses Modul
/// liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Structure.Internals.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Blöcke der angehefteten Zeilen.</summary>
  TAtlasStickyLinesValues = record
    /// <summary>Was der Kopf zeigt (editor.stickyScrollTypes, …Routines): Klassen/Records und Routinen der
    /// Gliederung.</summary>
    StickyScrollTypes: Boolean;
    StickyScrollRoutines: Boolean;
    /// <summary>Große if/else-Blöcke im Kopf (#1230, editor.stickyScrollBlocks).</summary>
    StickyScrollBlocks: Boolean;
    /// <summary>Weitere große Anweisungsblöcke im Kopf: for/while/repeat, try, case, with
    /// (editor.stickyScrollLoops, …Try, …Case, …With).</summary>
    StickyScrollLoops: Boolean;
    StickyScrollTry: Boolean;
    StickyScrollCase: Boolean;
    StickyScrollWith: Boolean;
  end;

  /// <summary>Zugang zu TAtlasStickyLinesValues.</summary>
  TAtlasStickyLinesSettings = class(TAtlasModuleSettings<TAtlasStickyLinesValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasStickyLinesValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasStickyLinesSettings }

class procedure TAtlasStickyLinesSettings.Exchange(
  var AValues: TAtlasStickyLinesValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('StickyScrollTypes', AValues.StickyScrollTypes);
  AIo.Flag('StickyScrollRoutines', AValues.StickyScrollRoutines);
  AIo.Flag('StickyScrollBlocks', AValues.StickyScrollBlocks);
  AIo.Flag('StickyScrollLoops', AValues.StickyScrollLoops);
  AIo.Flag('StickyScrollTry', AValues.StickyScrollTry);
  AIo.Flag('StickyScrollCase', AValues.StickyScrollCase);
  AIo.Flag('StickyScrollWith', AValues.StickyScrollWith);
end;

end.
