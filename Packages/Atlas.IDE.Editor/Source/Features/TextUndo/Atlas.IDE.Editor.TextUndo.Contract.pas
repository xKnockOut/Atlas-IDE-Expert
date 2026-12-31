/// <summary>Vertrag von „Strg+Z nur für Textänderungen“: Puffer, Ergebnis, Rechnung und Befehle.</summary>
/// <remarks>
/// Vertrag von „Strg+Z nur für Textänderungen“ (#3412): Der Rückgängig-Puffer der IDE enthält auch reine
/// Cursorsprünge. Ist editor.undoSingleStep an, nimmt Atlas so viele Schritte zurück (bzw. stellt sie wieder her), bis
/// sich der Text geändert hat. Gerechnet wird in Atlas.IDE.Editor.TextUndo.Internals.Steps über IAtlasTextUndoSurface;
/// Atlas.IDE.Editor.TextUndo.Providers.Rules stellt das als IAtlasTextUndoRules für den Editorteil
/// (Atlas.IDE.Editor.TextUndo.Hosting.Editor) bereit.</remarks>
unit Atlas.IDE.Editor.TextUndo.Contract;

interface

uses
  System.SysUtils;

type
  /// <summary>Puffer, an dem zurückgenommen wird; im Editor der IOTAEditBuffer, in Tests eine Attrappe.</summary>
  IAtlasTextUndoSurface = interface
    ['{3C8A61D2-4F0B-4B7E-A5D9-1E62C7B04F83}']
    /// <summary>Ganzer Text des Puffers.</summary>
    function Text: string;
    /// <summary>Einen Schritt zurücknehmen (ARedo False) bzw. wiederherstellen; False, wenn es keinen mehr gibt.
    /// </summary>
    function Step(ARedo: Boolean): Boolean;
  end;

  /// <summary>Ergebnis eines Tastendrucks.</summary>
  TAtlasTextUndoResult = record
    /// <summary>Schritte der IDE, die zurückgenommen bzw. wiederhergestellt wurden.</summary>
    Steps: Integer;
    /// <summary>Der Text hat sich dabei geändert.</summary>
    Changed: Boolean;
  end;

  /// <summary>Rechnungen von „Strg+Z nur für Textänderungen“; ohne Fenster und ohne Open Tools API.</summary>
  IAtlasTextUndoRules = interface
    ['{9B27E4F1-6C3D-4A85-8E10-D5F3A29C6B47}']
    /// <summary>Schritte an ASurface zurücknehmen (ARedo False) bzw. wiederherstellen, bis sich der Text geändert hat,
    /// höchstens AMaxSteps.</summary>
    function Run(const ASurface: IAtlasTextUndoSurface; ARedo: Boolean; AMaxSteps: Integer): TAtlasTextUndoResult;
  end;

  /// <summary>Befehle des Features für die Tasten; leer (Default), solange das Feature nicht läuft. False gibt die
  /// Taste an die IDE.</summary>
  TAtlasTextUndoActions = record
    TryUndo: TFunc<Boolean>;
    TryRedo: TFunc<Boolean>;
  end;

implementation

end.
