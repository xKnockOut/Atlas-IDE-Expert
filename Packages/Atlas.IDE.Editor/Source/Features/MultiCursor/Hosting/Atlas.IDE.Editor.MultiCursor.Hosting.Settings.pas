/// <summary>Einstellungen der Mehrfachcursor, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.MultiCursor.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings,
  Atlas.IDE.Editor.Framework.SettingChoices;

type
  /// <summary>Einstellungen: Mehrfachcursor.</summary>
  TAtlasMultiCursorValues = record
    /// <summary>Markierung beim Tippen eines öffnenden Zeichens umschließen (#672, editor.wrapSelection).</summary>
    WrapSelection: Boolean;
    /// <summary>Zeichen, die umschließen, aus ([{'&lt; (#672, editor.wrapSelection.chars).</summary>
    WrapSelectionChars: string;
    /// <summary>cMultiCursorModifierAlt oder cMultiCursorModifierCtrl (#589, editor.multiCursorModifier).</summary>
    MultiCursorModifier: string;
    /// <summary>cMultiCursorBoxShortLinesEnd oder cMultiCursorBoxShortLinesSkip (#2290,
    /// editor.multiCursor.boxShortLines).</summary>
    MultiCursorBoxShortLines: string;
  end;

  /// <summary>Zugang zu TAtlasMultiCursorValues.</summary>
  TAtlasMultiCursorSettings = class(TAtlasModuleSettings<TAtlasMultiCursorValues>)
  public const
    /// <summary>Werte von editor.multiCursorModifier (#589): Taste für den Klick mit neuer Marke.</summary>
    cMultiCursorModifierAlt = TAtlasMultiCursorChoices.cModifierAlt;
    cMultiCursorModifierCtrl = TAtlasMultiCursorChoices.cModifierCtrl;
    /// <summary>Zeilen, die den Rahmen nicht erreichen (#2290, editor.multiCursor.boxShortLines): Marke am
    /// Zeilenende bzw. keine.</summary>
    cMultiCursorBoxShortLinesEnd = TAtlasMultiCursorChoices.cBoxShortLinesEnd;
    cMultiCursorBoxShortLinesSkip = TAtlasMultiCursorChoices.cBoxShortLinesSkip;
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasMultiCursorValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasMultiCursorValues); override;
  end;

implementation

{ TAtlasMultiCursorSettings }

class procedure TAtlasMultiCursorSettings.Exchange(
  var AValues: TAtlasMultiCursorValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('WrapSelection', AValues.WrapSelection);
  AIo.Text('WrapSelectionChars', AValues.WrapSelectionChars);
  AIo.Text('MultiCursorModifier', AValues.MultiCursorModifier);
  AIo.Text('MultiCursorBoxShortLines', AValues.MultiCursorBoxShortLines);
end;

class procedure TAtlasMultiCursorSettings.Normalize(var AValues: TAtlasMultiCursorValues);
begin
  AValues.MultiCursorModifier := Choice(AValues.MultiCursorModifier, [cMultiCursorModifierAlt,
    cMultiCursorModifierCtrl]);
  AValues.MultiCursorBoxShortLines := Choice(AValues.MultiCursorBoxShortLines, [cMultiCursorBoxShortLinesEnd,
    cMultiCursorBoxShortLinesSkip]);
end;

end.
