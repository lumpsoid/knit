/// Which way a link points relative to the focused entity (spec §4.4):
/// [outgoing] = a link this entity is the source of (links-out); [incoming] =
/// a link this entity is the target of (linked-from / backlink, §8.6.2).
enum ConnectionDirection { outgoing, incoming }
