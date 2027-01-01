/// <summary>Gespeicherte Werte der Auswahlfelder, die ein Feature des Moduls auswertet und der Optionsdialog
/// anbietet.</summary>
/// <remarks>
/// Die Seite „Editor“ (Atlas.IDE.Editor.Settings) und die Features kennen einander nicht; damit beide dieselben Werte
/// nennen, stehen sie hier. Nur Konstanten.</remarks>
unit Atlas.IDE.Editor.Framework.SettingChoices;

interface

type
  /// <summary>Werte der Einstellungen für mehrere Einfügemarken.</summary>
  TAtlasMultiCursorChoices = record
  public const
    /// <summary>Werte von editor.multiCursorModifier (#589): Taste für den Klick mit neuer Marke.</summary>
    cModifierAlt = 'alt';
    cModifierCtrl = 'ctrl';
    /// <summary>Zeilen, die den Rahmen nicht erreichen (#2290, editor.multiCursor.boxShortLines): Marke am
    /// Zeilenende bzw. keine.</summary>
    cBoxShortLinesEnd = 'end';
    cBoxShortLinesSkip = 'skip';
  end;

  /// <summary>Werte der Einstellungen für die Tipphilfen.</summary>
  TAtlasTypingChoices = record
  public const
    /// <summary>Werte von editor.completeStatement.beginEnd (#697).</summary>
    cBeginEndAlways = 'always';
    cBeginEndMultiLine = 'multiLine';
    cBeginEndNever = 'never';
    /// <summary>Werte von editor.completeStatement.tryKind (#697).</summary>
    cTryKindFinally = 'finally';
    cTryKindExcept = 'except';
    cTryKindAsk = 'ask';
    /// <summary>Werte von editor.pasteAs.objectKind (#2558): JSON-Objekte als Record oder Klasse.</summary>
    cPasteAsRecord = 'record';
    cPasteAsClass = 'class';
  end;

implementation

end.
