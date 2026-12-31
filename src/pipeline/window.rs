use crate::event::Event;
use std::collections::VecDeque;

// Event timestamps are i64 nanoseconds; after conversion to milliseconds,
// i64::MIN cannot represent a real timestamp. Zero can.
const UNINITIALIZED_TIME_MS: i64 = i64::MIN;

#[derive(Debug, Clone)]
pub enum WindowType {
    Tumbling { size_ms: i64 },
    Sliding { size_ms: i64, slide_ms: i64 },
    Count { count: usize },
}

pub struct WindowBuffer {
    pub window_type: WindowType,
    pub events: VecDeque<Event>,
    pub last_slide_time_ms: i64,
}

impl WindowBuffer {
    pub fn new(window_type: WindowType) -> Self {
        Self {
            window_type,
            events: VecDeque::new(),
            last_slide_time_ms: UNINITIALIZED_TIME_MS,
        }
    }

    pub fn push(&mut self, event: Event) -> Option<Vec<Event>> {
        match self.window_type {
            WindowType::Count { count } => {
                self.events.push_back(event);
                if self.events.len() >= count {
                    let out: Vec<Event> = self.events.drain(..).collect();
                    Some(out)
                } else {
                    None
                }
            }
            WindowType::Tumbling { size_ms } => {
                let ts_ms = event.timestamp_ns / 1_000_000;
                self.events.push_back(event);
                if self.last_slide_time_ms == UNINITIALIZED_TIME_MS {
                    self.last_slide_time_ms = ts_ms;
                }
                if ts_ms - self.last_slide_time_ms >= size_ms {
                    self.last_slide_time_ms = ts_ms;
                    let out: Vec<Event> = self.events.drain(..).collect();
                    Some(out)
                } else {
                    None
                }
            }
            WindowType::Sliding { size_ms, slide_ms } => {
                let ts_ms = event.timestamp_ns / 1_000_000;
                self.events.push_back(event);
                if self.last_slide_time_ms == UNINITIALIZED_TIME_MS {
                    self.last_slide_time_ms = ts_ms;
                }
                if ts_ms - self.last_slide_time_ms >= slide_ms {
                    self.last_slide_time_ms = ts_ms;
                    let cutoff = ts_ms - size_ms;
                    // Arrival order can differ from event timestamps.
                    self.events
                        .retain(|event| event.timestamp_ns / 1_000_000 >= cutoff);
                    Some(self.events.iter().cloned().collect())
                } else {
                    None
                }
            }
        }
    }
}
